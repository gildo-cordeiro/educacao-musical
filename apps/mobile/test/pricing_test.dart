import 'package:escola_musica/domain/pricing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('suggestedMonthlyFee', () {
    test('drums use the drums price', () {
      expect(suggestedMonthlyFee(priceTier: 'drums', drumsPrice: 70, standardPrice: 60), 70);
    });

    test('other instruments use the standard price', () {
      expect(suggestedMonthlyFee(priceTier: 'standard', drumsPrice: 140, standardPrice: 120), 120);
    });
  });

  group('dueDayAfterStartChange', () {
    test('follows the start date while the due day matched it', () {
      expect(
        dueDayAfterStartChange(currentDueDay: 10, oldStart: DateTime(2027, 1, 10), newStart: DateTime(2027, 1, 15)),
        15,
      );
    });

    test('keeps a due day picked by hand', () {
      expect(
        dueDayAfterStartChange(currentDueDay: 5, oldStart: DateTime(2027, 1, 10), newStart: DateTime(2027, 1, 15)),
        5,
      );
    });
  });
}
