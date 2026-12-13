import '../formatters.dart';
import '../main.dart';
import 'billing_mappers.dart';

String _apiMonth(DateTime month) => toDbDate(month).substring(0, 7);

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
