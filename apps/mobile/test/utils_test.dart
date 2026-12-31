import 'dart:async';

import 'package:escola_musica/api/api_client.dart';
import 'package:escola_musica/utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('friendlyError passes through messages raised by our SQL', () {
    const error = PostgrestException(message: 'Só o dono pode cadastrar professores', code: 'P0001');
    expect(friendlyError(error), 'Só o dono pode cadastrar professores');
  });

  test('friendlyError falls back to the error code for constraints without a message', () {
    const error = PostgrestException(message: 'duplicate key value violates unique constraint "x"', code: '23505');
    expect(friendlyError(error), 'Esse cadastro já existe.');
  });

  test('friendlyError explains a new password equal to the current one', () {
    const error = AuthApiException('New password should be different from the old password.', statusCode: '422', code: 'same_password');
    expect(friendlyError(error), 'A senha nova precisa ser diferente da que você usa hoje.');
  });

  test('friendlyError explains a row-level security refusal', () {
    const error = PostgrestException(message: 'new row violates row-level security policy', code: '42501');
    expect(friendlyError(error), 'Você não tem permissão para fazer isso.');
  });

  test('friendlyError explains invalid input', () {
    const error = PostgrestException(message: 'invalid input syntax for type integer', code: '22P02');
    expect(friendlyError(error), 'Algum valor informado não é válido.');
  });

  test('friendlyError hides unknown errors behind a generic message', () {
    const error = PostgrestException(message: 'relation "x" does not exist', code: '42P01');
    expect(friendlyError(error), unknownErrorMessage);
    expect(friendlyError(StateError('boom')), unknownErrorMessage);
  });

  group('network errors', () {
    final errors = <Object>[
      ClientException('Failed host lookup'),
      TimeoutException('slow'),
      AuthRetryableFetchException(),
    ];

    test('are recognized', () {
      for (final e in errors) {
        expect(isNetworkError(e), isTrue, reason: '$e');
      }
      expect(isNetworkError(const PostgrestException(message: 'x', code: '23505')), isFalse);
    });

    test('say there is no connection', () {
      for (final e in errors) {
        expect(friendlyError(e), noConnectionMessage);
      }
    });
  });

  test('friendlyError translates known constraint violations', () {
    const error = PostgrestException(
      message: 'new row for relation "enrollments" violates check constraint "enrollments_monthly_fee_positive"',
      code: '23514',
    );
    expect(friendlyError(error), 'A mensalidade precisa ser maior que zero.');
  });

  test('friendlyError explains a duplicate catalog name', () {
    const error = PostgrestException(
      message: 'duplicate key value violates unique constraint "rooms_name_unique"',
      code: '23505',
    );
    expect(friendlyError(error), 'Já existe uma sala com esse nome.');
  });

  test('emptyToNull trims and turns blanks into null', () {
    expect(emptyToNull('  '), isNull);
    expect(emptyToNull(' Ana '), 'Ana');
  });

  group('whatsAppUri', () {
    test('adds Brazil\'s country code and keeps only digits', () {
      expect(whatsAppUri('(84) 99999-0000', 'Oi')!.toString(), 'https://wa.me/5584999990000?text=Oi');
    });

    test('keeps a number that already has the country code', () {
      expect(whatsAppUri('+55 84 99999-0000', 'Oi')!.path, '/5584999990000');
    });

    test('drops the trunk zero', () {
      expect(whatsAppUri('084 99999-0000', 'Oi')!.path, '/5584999990000');
    });

    test('encodes the message', () {
      expect(whatsAppUri('84999990000', 'Olá, Ana!')!.queryParameters['text'], 'Olá, Ana!');
    });

    test('returns null without a usable phone', () {
      expect(whatsAppUri(null, 'Oi'), isNull);
      expect(whatsAppUri('9999-0000', 'Oi'), isNull);
    });
  });

  test('friendlyError explains a weak password', () {
    final error = AuthWeakPasswordException(message: 'weak', statusCode: '422', reasons: []);
    expect(friendlyError(error), startsWith('Senha fraca'));
  });

  test('friendlyError explains a double booking', () {
    const error = PostgrestException(
      message: 'conflicting key value violates exclusion constraint "slots_room_conflict"',
      code: '23P01',
    );
    expect(friendlyError(error), 'Essa sala já está ocupada nesse dia e horário.');
  });

  group('friendlyError for API errors', () {
    test('a refused token means the session expired', () {
      expect(friendlyError(const ApiException(401)), 'Sua sessão expirou. Saia e entre de novo.');
    });

    test('a forbidden request means no permission, whatever the message', () {
      expect(friendlyError(const ApiException(403, message: 'Forbidden')), 'Você não tem permissão para fazer isso.');
    });

    test('the API\'s own message is shown for other client errors', () {
      expect(friendlyError(const ApiException(409, message: 'Essa matrícula já foi encerrada.')),
          'Essa matrícula já foi encerrada.');
    });

    test('not found without a message', () {
      expect(friendlyError(const ApiException(404)), 'Não encontramos esse cadastro.');
    });

    test('a server failure says so', () {
      expect(friendlyError(const ApiException(503)), 'Algo deu errado. Tente de novo daqui a pouco.');
    });
  });
}
