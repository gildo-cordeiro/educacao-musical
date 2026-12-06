import 'package:intl/intl.dart';

final currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$');
final shortDateFormat = DateFormat('dd/MM/yyyy');
final timeFormat = DateFormat('HH:mm');

String formatCurrency(num? value) => currencyFormat.format(value ?? 0);

String toDbDate(DateTime d) => d.toIso8601String().substring(0, 10);

String formatDecimalInput(num value) => value.toStringAsFixed(2).replaceAll('.', ',');

num? parseDecimal(String? text) => num.tryParse((text ?? '').trim().replaceAll(',', '.'));

String formatDateTime(DateTime d) => '${shortDateFormat.format(d)} às ${timeFormat.format(d)}';
