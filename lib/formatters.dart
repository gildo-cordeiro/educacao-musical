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

String formatHourMinute(int hour, int minute) =>
    '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

String formatSlotTime(Map<String, dynamic> slot) =>
    '${weekdayName(slot['weekday'])} ${formatDbTime(slot['start_time'])}';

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

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Dart counts Monday as 1 and Sunday as 7; `slots.weekday` counts Sunday as 0.
String weekdayOf(DateTime d) => weekdayName(d.weekday % 7);

String formatLongDate(DateTime d) => '${d.day} de ${monthName(d)} de ${d.year}';
