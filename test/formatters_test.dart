import 'package:escola_musica/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseDecimal', () {
    test('accepts comma or dot as decimal separator', () {
      expect(parseDecimal('70,50'), 70.5);
      expect(parseDecimal('70.50'), 70.5);
      expect(parseDecimal(' 60 '), 60);
    });

    test('returns null for empty or invalid text', () {
      expect(parseDecimal(''), isNull);
      expect(parseDecimal(null), isNull);
      expect(parseDecimal('abc'), isNull);
    });
  });

  test('toDbDate keeps only the date part', () {
    expect(toDbDate(DateTime(2027, 2, 5, 14, 30)), '2027-02-05');
  });

  test('formatCurrency uses Brazilian format', () {
    expect(formatCurrency(1234.5), contains('1.234,50'));
  });
}
