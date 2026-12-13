import 'package:escola_musica/api/billing_mappers.dart';
import 'package:escola_musica/domain/invoices.dart';
import 'package:escola_musica/domain/payouts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an API invoice becomes the map the screens and domain functions read', () {
    final invoice = invoiceFromApi({
      'id': 7,
      'referenceMonth': '2027-03-01',
      'dueDate': '2027-03-10',
      'amount': 150.0,
      'status': 'overdue',
      'paidOn': null,
      'paymentMethod': null,
      'cardFee': 0,
      'studentName': 'Ana',
      'studentPhone': null,
      'guardianName': 'Mãe da Ana',
      'guardianPhone': '84 99999-0000',
      'instrumentName': 'Violão',
    });

    expect(studentName(invoice), 'Ana');
    expect(instrumentName(invoice), 'Violão');
    expect(canRemind(invoice), isTrue);
    expect(reminderContact(invoice).phone, '84 99999-0000');
    expect(monthTotals([invoice]).expected, 150);
  });

  test('an invoice without a guardian has none', () {
    final invoice = invoiceFromApi({
      'id': 1,
      'referenceMonth': '2027-03-01',
      'dueDate': '2027-03-10',
      'amount': 100,
      'status': 'open',
      'cardFee': 0,
      'studentName': 'Bia',
      'studentPhone': '84 98888-0000',
      'guardianName': null,
      'guardianPhone': null,
      'instrumentName': 'Piano',
    });

    expect(invoice['enrollment']['student']['guardian'], isNull);
    expect(reminderContact(invoice).phone, '84 98888-0000');
  });

  test('an API payout becomes the map the payouts screen groups by teacher', () {
    final payout = payoutFromApi({
      'id': 3,
      'amount': 75,
      'status': 'pending',
      'paidOn': null,
      'teacherId': 9,
      'teacherName': 'Prof',
      'teacherPixKey': 'pix-prof',
      'referenceMonth': '2027-03-01',
      'studentName': 'Caio',
      'instrumentName': 'Violão',
    });

    final groups = groupPayoutsByTeacher([payout]);
    expect(groups.single.name, 'Prof');
    expect(groups.single.pixKey, 'pix-prof');
    expect(groups.single.pendingIds, [3]);
    expect(payoutStudentName(payout), 'Caio');
  });
}
