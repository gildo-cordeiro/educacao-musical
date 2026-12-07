import 'package:escola_musica/domain/payouts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/payouts.dart';

void main() {
  test('totals split pending and paid', () {
    final totals = payoutTotals([
      payout(1, 'Ana', amount: 75),
      payout(2, 'Bia', amount: 50, paidOn: '2027-03-12'),
    ]);
    expect(totals.pending, 75);
    expect(totals.paid, 50);
    expect(totals.total, 125);
  });

  test('groups by teacher: those with something to pay first, pending payouts first', () {
    final groups = groupPayoutsByTeacher([
      payout(1, 'Caio', teacherId: 2, teacher: 'Zeca', amount: 40),
      payout(2, 'Bia', teacherId: 1, teacher: 'Ana', paidOn: '2027-03-12'),
      payout(3, 'Duda', teacherId: 3, teacher: 'Beto', paidOn: '2027-03-12'),
      payout(4, 'Ana', teacherId: 2, teacher: 'Zeca', paidOn: '2027-03-12'),
      payout(5, 'Edu', teacherId: 2, teacher: 'Zeca'),
      payout(6, 'Ágata', teacherId: 1, teacher: 'Ana'),
    ]);
    expect(groups.map((g) => g.name), ['Ana', 'Zeca', 'Beto']);
    expect(groups[0].payouts.map(payoutStudentName), ['Ágata', 'Bia']);
    expect(groups[1].payouts.map(payoutStudentName), ['Caio', 'Edu', 'Ana']);
    expect(groups[1].pendingIds, [1, 5]);
    expect(groups[1].totals.pending, 115);
    expect(groups[2].pendingIds, isEmpty);
  });

  test('a blank Pix key counts as none', () {
    expect(groupPayoutsByTeacher([payout(1, 'Ana', pixKey: '  ')]).single.pixKey, isNull);
    expect(groupPayoutsByTeacher([payout(1, 'Ana', pixKey: ' 84999 ')]).single.pixKey, '84999');
  });
}
