import 'package:escola_musica/domain/profile_name.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a real name is used', () {
    expect(greetingName('Gildo', 'gildocordeiro2.0@example.com'), 'Gildo');
    expect(greetingName(' Ana Souza ', '5584999990000@tel.invalid'), 'Ana Souza');
  });

  test('the placeholder taken from the e-mail is not a name', () {
    expect(greetingName('gildocordeiro2.0', 'gildocordeiro2.0@example.com'), isNull);
  });

  test('a saved name that only differs in case from the e-mail is a name', () {
    expect(greetingName('Gildo', 'gildo@example.com'), 'Gildo');
  });

  test('a missing name is not a name', () {
    expect(greetingName(null, 'a@example.com'), isNull);
    expect(greetingName('  ', null), isNull);
  });
}
