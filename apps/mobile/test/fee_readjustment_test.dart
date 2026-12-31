import 'package:escola_musica/domain/fee_readjustment.dart';
import 'package:flutter_test/flutter_test.dart';

FeeDifference _difference(int id, String plan, String instrument, num current, num planFee) => FeeDifference(
      enrollmentId: id,
      studentName: 'Aluno $id',
      instrumentName: instrument,
      planName: plan,
      currentFee: current,
      planFee: planFee,
    );

void main() {
  group('groupFeeDifferences', () {
    test('groups by plan and current value, listing each instrument once', () {
      final groups = groupFeeDifferences([
        _difference(1, 'Start', 'Violão', 60, 70),
        _difference(2, 'Start', 'Teclado', 60, 70),
        _difference(3, 'Start', 'Violão', 60, 70),
        _difference(4, 'Comfort', 'Teclado', 120, 140),
      ]);
      expect(groups.map((g) => g.planName), ['Start', 'Comfort']);
      expect(groups.map((g) => g.members.length), [3, 1]);
      expect(groups.first.instrumentNames, ['Violão', 'Teclado']);
    });

    test('preselects only the largest group of each plan', () {
      final groups = groupFeeDifferences([
        _difference(1, 'Start', 'Violão', 60, 70),
        _difference(2, 'Start', 'Violão', 60, 70),
        _difference(3, 'Start', 'Violão', 50, 70),
        _difference(4, 'Comfort', 'Teclado', 120, 140),
      ]);
      expect(groups.map((g) => g.preselected), [true, false, true]);
    });

    test('preselects the largest group of each plan price when both tiers differ', () {
      final groups = groupFeeDifferences([
        _difference(1, 'Start', 'Violão', 60, 70),
        _difference(2, 'Start', 'Bateria', 80, 90),
      ]);
      expect(groups.map((g) => g.preselected), [true, true]);
    });

    test('sums how much the monthly total changes', () {
      final groups = groupFeeDifferences([
        _difference(1, 'Start', 'Violão', 60, 70),
        _difference(2, 'Start', 'Violão', 60, 70),
      ]);
      expect(groups.single.monthlyIncrease, 20);
    });
  });

  group('readjustment months', () {
    test('offers the current and the next month, in Portuguese', () {
      final months = readjustmentMonths(DateTime(2026, 12, 31));
      expect(months.map(readjustmentMonthValue), ['2026-12', '2027-01']);
      expect(months.map(readjustmentMonthLabel), ['Dezembro de 2026', 'Janeiro de 2027']);
    });
  });
}
