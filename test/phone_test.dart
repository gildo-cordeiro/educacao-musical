import 'package:escola_musica/domain/phone.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('normalizePhone adds the country code and drops formatting', () {
    expect(normalizePhone('(84) 99999-0000'), '5584999990000');
    expect(normalizePhone('+55 84 99999-0000'), '5584999990000');
    expect(normalizePhone('084 99999-0000'), '5584999990000');
    expect(normalizePhone('9999-0000'), isNull);
    expect(normalizePhone(null), isNull);
    expect(normalizePhone('84 99999-00001'), isNull, reason: 'an extra digit');
    expect(normalizePhone('1 84 99999-0000'), isNull, reason: 'another country code');
  });

  test('the same phone typed differently gives the same teacher login', () {
    expect(teacherLoginEmail('(84) 99999-0000'), '5584999990000@tel.invalid');
    expect(teacherLoginEmail('84999990000'), teacherLoginEmail('+55 84 99999-0000'));
    expect(teacherLoginEmail('123'), isNull);
  });

  test('isTeacherLoginEmail tells phone logins from real e-mails', () {
    expect(isTeacherLoginEmail('5584999990000@tel.invalid'), isTrue);
    expect(isTeacherLoginEmail('dono@escola.com'), isFalse);
    expect(isTeacherLoginEmail(null), isFalse);
  });

  test('loginEmail takes an e-mail or a phone', () {
    expect(loginEmail(' Dono@Escola.com '), 'dono@escola.com');
    expect(loginEmail('84 99999-0000'), '5584999990000@tel.invalid');
    expect(loginEmail('abc'), isNull);
  });
}
