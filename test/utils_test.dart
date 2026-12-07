import 'package:escola_musica/utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('friendlyError passes through messages raised by our SQL', () {
    const error = PostgrestException(message: 'Só o dono pode cadastrar professores', code: 'P0001');
    expect(friendlyError(error), 'Só o dono pode cadastrar professores');
  });

  test('friendlyError hides other database messages', () {
    const error = PostgrestException(message: 'duplicate key value', code: '23505');
    expect(friendlyError(error), startsWith('Não foi possível salvar'));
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

  test('friendlyError shows the message sent by our Edge Function', () {
    const error = FunctionException(status: 400, details: {'error': 'Informe um e-mail válido.'});
    expect(friendlyError(error), 'Informe um e-mail válido.');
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
}
