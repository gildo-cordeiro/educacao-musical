import 'text.dart';

class PayoutTotals {
  const PayoutTotals({required this.pending, required this.paid});
  final num pending;
  final num paid;
  num get total => pending + paid;
}

PayoutTotals payoutTotals(Iterable<Map<String, dynamic>> payouts) {
  num pending = 0, paid = 0;
  for (final p in payouts) {
    final amount = p['amount'] as num;
    if (isPaid(p)) {
      paid += amount;
    } else {
      pending += amount;
    }
  }
  return PayoutTotals(pending: pending, paid: paid);
}

bool isPaid(Map<String, dynamic> payout) => payout['status'] == 'paid';

/// One teacher's payouts in a month, pending first.
class TeacherPayouts {
  TeacherPayouts({required this.name, required this.pixKey, required this.payouts});
  final String name;
  final String? pixKey;
  final List<Map<String, dynamic>> payouts;

  PayoutTotals get totals => payoutTotals(payouts);
  List<int> get pendingIds => [for (final p in payouts) if (!isPaid(p)) p['id'] as int];
}

/// Teachers with something to pay come first, then by name.
List<TeacherPayouts> groupPayoutsByTeacher(List<Map<String, dynamic>> payouts) {
  final byTeacher = <int, List<Map<String, dynamic>>>{};
  for (final p in payouts) {
    byTeacher.putIfAbsent(p['teacher']['id'] as int, () => []).add(p);
  }
  int rank(Map<String, dynamic> p) => isPaid(p) ? 1 : 0;
  final groups = [
    for (final list in byTeacher.values)
      TeacherPayouts(
        name: list.first['teacher']['name'],
        pixKey: _blankToNull(list.first['teacher']['pix_key']),
        payouts: list
          ..sort((a, b) {
            final byRank = rank(a).compareTo(rank(b));
            return byRank != 0
                ? byRank
                : foldAccents(payoutStudentName(a)).compareTo(foldAccents(payoutStudentName(b)));
          }),
      ),
  ];
  groups.sort((a, b) {
    final aDone = a.pendingIds.isEmpty ? 1 : 0;
    final bDone = b.pendingIds.isEmpty ? 1 : 0;
    return aDone != bDone ? aDone.compareTo(bDone) : foldAccents(a.name).compareTo(foldAccents(b.name));
  });
  return groups;
}

String? _blankToNull(String? text) => (text ?? '').trim().isEmpty ? null : text!.trim();

String payoutStudentName(Map<String, dynamic> payout) => payout['invoice']['enrollment']['student']['name'];

String payoutInstrumentName(Map<String, dynamic> payout) =>
    payout['invoice']['enrollment']['instrument']['name'];
