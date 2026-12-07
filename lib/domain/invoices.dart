import '../formatters.dart';

/// Labels for `invoices_with_status.computed_status`, in the order the filters show them.
const invoiceStatusLabels = {
  'overdue': 'Atrasada',
  'due_soon': 'A vencer',
  'open': 'Aberta',
  'paid': 'Paga',
};

const _monthNames = [
  'janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho',
  'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro',
];

String monthName(DateTime month) => _monthNames[month.month - 1];

String formatMonth(DateTime month) {
  final name = monthName(month);
  return '${name[0].toUpperCase()}${name.substring(1)} de ${month.year}';
}

DateTime monthStart(DateTime d) => DateTime(d.year, d.month);

DateTime addMonths(DateTime month, int months) => DateTime(month.year, month.month + months);

class MonthTotals {
  const MonthTotals({required this.expected, required this.received});
  final num expected;
  final num received;
  num get pending => expected - received;
}

MonthTotals monthTotals(List<Map<String, dynamic>> invoices) {
  num expected = 0, received = 0;
  for (final i in invoices) {
    final amount = i['amount'] as num;
    expected += amount;
    if (i['computed_status'] == 'paid') received += amount;
  }
  return MonthTotals(expected: expected, received: received);
}

String foldAccents(String text) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const to = 'aaaaaeeeeiiiiooooouuuucn';
  final lower = text.toLowerCase();
  final buffer = StringBuffer();
  for (final char in lower.split('')) {
    final i = from.indexOf(char);
    buffer.write(i < 0 ? char : to[i]);
  }
  return buffer.toString();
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
    return byDue != 0 ? byDue : studentName(a).compareTo(studentName(b));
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
