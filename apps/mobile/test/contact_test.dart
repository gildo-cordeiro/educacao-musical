import 'package:escola_musica/domain/contact.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('emailProblem', () {
    test('accepts a normal address', () => expect(emailProblem(' ana@exemplo.com '), isNull));
    test('asks for an address', () => expect(emailProblem('  '), 'Informe o e-mail'));
    test('refuses an address that is not complete', () {
      expect(emailProblem('ana@exemplo'), contains('não parece certo'));
      expect(emailProblem('ana exemplo@a.com'), contains('não parece certo'));
    });
  });

  group('phoneProblem', () {
    test('accepts a phone with area code', () => expect(phoneProblem('(85) 98765-4321'), isNull));
    test('asks for the area code', () => expect(phoneProblem('987654321'), 'Informe o celular com DDD'));
    test('asks for a phone', () => expect(phoneProblem(''), 'Informe o celular'));
  });

  group('loginProblem', () {
    test('accepts an e-mail or a phone', () {
      expect(loginProblem('ana@exemplo.com'), isNull);
      expect(loginProblem('85 98765-4321'), isNull);
    });
    test('refuses the rest', () {
      expect(loginProblem(''), 'Informe o e-mail ou o celular');
      expect(loginProblem('12345'), 'Informe um e-mail ou um celular com DDD');
    });
  });

  group('ProfileEmail', () {
    test('reads the answer of the API', () {
      final email = ProfileEmail.fromJson({'email': 'a@b.com', 'confirmed': false, 'viaPhone': true});
      expect(email.email, 'a@b.com');
      expect(email.needsAttention, isTrue);
    });

    test('a login by e-mail or a confirmed e-mail needs nothing', () {
      expect(const ProfileEmail(email: 'a@b.com', confirmed: true, viaPhone: true).needsAttention, isFalse);
      expect(const ProfileEmail(email: 'a@b.com', confirmed: true, viaPhone: false).needsAttention, isFalse);
    });
  });

  group('isEmailNoticeDismissed', () {
    final now = DateTime(2026, 12, 31);

    test('is quiet for 30 days', () {
      expect(isEmailNoticeDismissed(now.subtract(const Duration(days: 29)).millisecondsSinceEpoch, now), isTrue);
      expect(isEmailNoticeDismissed(now.subtract(const Duration(days: 31)).millisecondsSinceEpoch, now), isFalse);
    });

    test('shows when nothing was stored', () => expect(isEmailNoticeDismissed(null, now), isFalse));
  });

  test('passwordProblem asks for 6 characters', () {
    expect(passwordProblem('12345'), 'Use pelo menos 6 caracteres');
    expect(passwordProblem('123456'), isNull);
  });
}
