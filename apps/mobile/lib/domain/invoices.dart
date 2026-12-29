import '../formatters.dart';
import 'text.dart';

/// Labels for `invoices_with_status.computed_status`, in the order the filters show them.
const invoiceStatusLabels = {
  'overdue': 'Atrasada',
  'due_soon': 'A vencer',
  'open': 'Aberta',
  'paid': 'Paga',
};

/// Values of the `payment_method` enum, in the order the payment dialog shows them.
const paymentMethodLabels = {
  'pix': 'Pix',
  'cash': 'Dinheiro',
  'card': 'Cartão',
};

class MonthTotals {
  const MonthTotals({required this.expected, required this.received, this.schoolNet = 0});
  final num expected;
  final num received;
  final num schoolNet;
  num get pending => expected - received;
}

MonthTotals monthTotals(List<Map<String, dynamic>> invoices) {
  num expected = 0, received = 0, schoolNet = 0;
  for (final i in invoices) {
    final amount = i['amount'] as num;
    expected += amount;
    if (i['computed_status'] == 'paid') {
      received += amount;
      schoolNet += (i['school_net'] as num?) ?? 0;
    }
  }
  return MonthTotals(expected: expected, received: received, schoolNet: schoolNet);
}

/// Unpaid first (so overdue lead), then by due date and student name.
List<Map<String, dynamic>> filterInvoices(
  List<Map<String, dynamic>> invoices, {
  String? status,
  String search = '',
}) {
  final query = foldAccents(search.trim());
  final list = invoices
      .where((i) => status == null || i['computed_status'] == status)
      .where((i) => query.isEmpty || foldAccents(studentName(i)).contains(query))
      .toList();
  int rank(Map<String, dynamic> i) => i['computed_status'] == 'paid' ? 1 : 0;
  list.sort((a, b) {
    final byRank = rank(a).compareTo(rank(b));
    if (byRank != 0) return byRank;
    final byDue = (a['due_date'] as String).compareTo(b['due_date'] as String);
    return byDue != 0 ? byDue : foldAccents(studentName(a)).compareTo(foldAccents(studentName(b)));
  });
  return list;
}

String studentName(Map<String, dynamic> invoice) => invoice['enrollment']['student']['name'];

String instrumentName(Map<String, dynamic> invoice) => invoice['enrollment']['instrument']['name'];

bool canRemind(Map<String, dynamic> invoice) =>
    invoice['computed_status'] == 'overdue' || invoice['computed_status'] == 'due_soon';

/// The student's phone, or the guardian's when the student has none (children usually don't).
({String? phone, String name}) reminderContact(Map<String, dynamic> invoice) {
  final student = invoice['enrollment']['student'];
  final guardian = student['guardian'];
  final studentPhone = student['phone'] as String?;
  if ((studentPhone ?? '').trim().isNotEmpty || guardian == null) {
    return (phone: studentPhone, name: student['name']);
  }
  return (phone: guardian['phone'] as String?, name: guardian['name'] as String);
}

String reminderMessage(Map<String, dynamic> invoice) {
  final contact = reminderContact(invoice);
  final student = studentName(invoice);
  final month = monthName(DateTime.parse(invoice['reference_month']));
  final due = shortDateFormat.format(DateTime.parse(invoice['due_date']));
  final whose = contact.name == student ? 'sua mensalidade' : 'a mensalidade de $student';
  final what = '$whose de ${instrumentName(invoice)} referente a $month, '
      'no valor de ${formatCurrency(invoice['amount'])}';
  final body = invoice['computed_status'] == 'overdue'
      ? 'Passando para lembrar que $what, venceu em $due e ainda está em aberto. '
          'Se já pagou, por favor desconsidere.'
      : 'Passando para lembrar que $what, vence em $due.';
  return 'Olá, ${contact.name}! Aqui é da escola de música. $body';
}

/// "Paga em 05/03/2027 · Cartão (taxa R$ 3,50)" for a paid invoice.
String paymentSummary(Map<String, dynamic> invoice) {
  final paidOn = shortDateFormat.format(DateTime.parse(invoice['paid_on']));
  final method = paymentMethodLabels[invoice['payment_method']] ?? '';
  final fee = (invoice['card_fee'] as num?) ?? 0;
  final feeText = fee > 0 ? ' (taxa ${formatCurrency(fee)})' : '';
  final net = invoice['school_net'] as num?;
  final netText = net == null ? '' : ' · Escola fica com ${formatCurrency(net)}';
  return 'Paga em $paidOn · $method$feeText$netText';
}

/// Validates the card machine fee typed in reais; empty means no fee.
String? cardFeeError(String? text, num amount) {
  if ((text ?? '').trim().isEmpty) return null;
  final fee = parseDecimal(text);
  if (fee == null || fee < 0 || (fee * 100).round() != fee * 100) return 'Informe um valor válido';
  if (fee >= amount) return 'A taxa precisa ser menor que a mensalidade';
  return null;
}
