import 'package:escola_musica/domain/age.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('age turns on the birthday, not before', () {
    final birth = DateTime(2010, 5, 20);
    expect(ageFrom(birth, today: DateTime(2026, 5, 19)), 15);
    expect(ageFrom(birth, today: DateTime(2026, 5, 20)), 16);
    expect(ageFrom(birth, today: DateTime(2026, 4, 30)), 15);
  });
}
