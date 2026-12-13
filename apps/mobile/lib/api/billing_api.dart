import '../formatters.dart';
import '../main.dart';

String _apiMonth(DateTime month) => toDbDate(month).substring(0, 7);

Map<String, dynamic> invoiceFromApi(Map<String, dynamic> json) {
  final guardianName = json['guardianName'] as String?;
  return {
    'id': json['id'],
    'reference_month': json['referenceMonth'],
    'due_date': json['dueDate'],
    'amount': json['amount'],
    'computed_status': json['status'],
    'paid_on': json['paidOn'],
    'payment_method': json['paymentMethod'],
    'card_fee': json['cardFee'],
    'enrollment': {
      'instrument': {'name': json['instrumentName']},
      'student': {
        'name': json['studentName'],
        'phone': json['studentPhone'],
        'guardian': guardianName == null ? null : {'name': guardianName, 'phone': json['guardianPhone']},
      },
    },
  };
}

Map<String, dynamic> payoutFromApi(Map<String, dynamic> json) => {
      'id': json['id'],
      'amount': json['amount'],
      'status': json['status'],
      'paid_on': json['paidOn'],
      'teacher': {'id': json['teacherId'], 'name': json['teacherName'], 'pix_key': json['teacherPixKey']},
      'invoice': {
        'reference_month': json['referenceMonth'],
        'enrollment': {
          'student': {'name': json['studentName']},
          'instrument': {'name': json['instrumentName']},
        },
      },
    };

Future<List<Map<String, dynamic>>> loadInvoices(DateTime month) async {
  final query = '?month=${_apiMonth(month)}';
  await api.postJson('/invoices/generate$query');
  final body = await api.getJson('/invoices$query');
  return [for (final i in body['invoices'] as List) invoiceFromApi(i as Map<String, dynamic>)];
}

Future<void> recordInvoicePayment(
  int invoiceId, {
  required DateTime paidOn,
  required String method,
  required num cardFee,
}) async {
  await api.postJson('/invoices/$invoiceId/payment', {
    'paidOn': toDbDate(paidOn),
    'method': method,
    if (method == 'card') 'cardFee': cardFee,
  });
}

Future<bool> undoInvoicePayment(int invoiceId) async {
  final body = await api.deleteJson('/invoices/$invoiceId/payment');
  return body['payoutKept'] as bool;
}

Future<List<Map<String, dynamic>>> loadPayouts(DateTime month) async {
  final body = await api.getJson('/payouts?month=${_apiMonth(month)}');
  return [for (final p in body['payouts'] as List) payoutFromApi(p as Map<String, dynamic>)];
}

Future<void> markPayoutsPaid(List<int> ids, DateTime paidOn) async {
  await api.postJson('/payouts/paid', {'ids': ids, 'paidOn': toDbDate(paidOn)});
}

Future<void> undoPayoutPayment(int id) async {
  await api.deleteJson('/payouts/$id/payment');
}
