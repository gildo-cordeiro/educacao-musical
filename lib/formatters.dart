import 'package:intl/intl.dart';

final currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$');
final shortDateFormat = DateFormat('dd/MM/yyyy');
final timeFormat = DateFormat('HH:mm');

String formatCurrency(num? value) => currencyFormat.format(value ?? 0);

String toDbDate(DateTime d) => d.toIso8601String().substring(0, 10);

String formatDecimalInput(num value) => value.toStringAsFixed(2).replaceAll('.', ',');

num? parseDecimal(String? text) => num.tryParse((text ?? '').trim().replaceAll(',', '.'));

String formatDateTime(DateTime d) => '${shortDateFormat.format(d)} às ${timeFormat.format(d)}';

const _weekdayNames = ['Domingo', 'Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado'];

/// [weekday] as stored in `slots`: 0 is Sunday.
String weekdayName(int weekday) => _weekdayNames[weekday];

/// PostgreSQL `time` comes as "14:00:00".
String formatDbTime(String time) => time.substring(0, 5);

String formatSlotTime(Map<String, dynamic> slot) =>
    '${weekdayName(slot['weekday'])} ${formatDbTime(slot['start_time'])}';
