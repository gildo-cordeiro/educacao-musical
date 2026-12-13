import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

final currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$');
final shortDateFormat = DateFormat('dd/MM/yyyy');
final timeFormat = DateFormat('HH:mm');

String formatCurrency(num? value) => currencyFormat.format(value ?? 0);

String toDbDate(DateTime d) => d.toIso8601String().substring(0, 10);

final _decimalInputFormat = NumberFormat('#,##0.00', 'pt_BR');

String formatDecimalInput(num value) => _decimalInputFormat.format(value);

/// Takes "1.500,00" (Brazilian, as the money fields show it) as well as "70.5".
num? parseDecimal(String? text) {
  var t = (text ?? '').trim();
  if (t.contains(',')) t = t.replaceAll('.', '').replaceAll(',', '.');
  return num.tryParse(t);
}

/// For a percentage field: "50", "12,5".
String formatPercentInput(num value) =>
    (value == value.roundToDouble() ? value.round().toString() : value.toString()).replaceAll('.', ',');

String _digits(String text) => text.replaceAll(RegExp(r'\D'), '');

/// Formats a Brazilian phone as far as it has been typed: (84) 9999-0000 or (84) 99999-0000.
/// Drops a leading 0 or 55 country code, so pasted numbers still fit.
String formatPhone(String text) {
  var d = _digits(text).replaceFirst(RegExp(r'^0+'), '');
  if (d.length > 11 && d.startsWith('55')) d = d.substring(2);
  if (d.length > 11) d = d.substring(0, 11);
  if (d.isEmpty) return '';
  if (d.length <= 2) return '($d';
  final area = d.substring(0, 2), rest = d.substring(2);
  if (rest.length <= 4) return '($area) $rest';
  final split = d.length == 11 ? 5 : 4;
  return '($area) ${rest.substring(0, split)}-${rest.substring(split)}';
}

/// Formats a CPF as far as it has been typed: 123.456.789-09.
String formatCpf(String text) {
  final d = _digits(text);
  final buffer = StringBuffer();
  for (var i = 0; i < d.length && i < 11; i++) {
    if (i == 3 || i == 6) buffer.write('.');
    if (i == 9) buffer.write('-');
    buffer.write(d[i]);
  }
  return buffer.toString();
}

/// Formats a CNPJ as far as it has been typed: 12.345.678/0001-95.
String formatCnpj(String text) {
  final d = _digits(text);
  final buffer = StringBuffer();
  for (var i = 0; i < d.length && i < 14; i++) {
    if (i == 2 || i == 5) buffer.write('.');
    if (i == 8) buffer.write('/');
    if (i == 12) buffer.write('-');
    buffer.write(d[i]);
  }
  return buffer.toString();
}

/// Formats typed digits as reais, filling from the cents: "1", "15", "1500" become 0,01, 0,15, 15,00.
String formatMoneyDigits(String text) {
  final d = _digits(text).replaceFirst(RegExp(r'^0+'), '');
  if (d.isEmpty) return '';
  return formatDecimalInput(int.parse(d.length > 9 ? d.substring(0, 9) : d) / 100);
}

/// Shows a stored phone the way the phone fields format it; anything that isn't a Brazilian phone stays as is.
String formatStoredPhone(String? phone) {
  if (phone == null) return '';
  final d = _digits(phone).replaceFirst(RegExp(r'^0+'), '');
  final national = d.length > 11 && d.startsWith('55') ? d.substring(2) : d;
  return national.length == 10 || national.length == 11 ? formatPhone(national) : phone;
}

/// Applies a digit mask such as [formatPhone] while typing, keeping the cursor after the same digit.
class DigitMaskFormatter extends TextInputFormatter {
  DigitMaskFormatter(this.format);

  final String Function(String) format;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var text = newValue.text;
    final cursor = newValue.selection.isValid ? newValue.selection.end : text.length;
    var digitsBefore = _digits(text.substring(0, cursor)).length;
    // Backspace over a separator would change nothing; delete the digit before it instead.
    final deletedSeparator = oldValue.text.length == text.length + 1 &&
        _digits(oldValue.text) == _digits(text) &&
        oldValue.selection.isCollapsed &&
        oldValue.selection.end == cursor + 1;
    if (deletedSeparator && digitsBefore > 0) {
      final d = _digits(text);
      text = d.substring(0, digitsBefore - 1) + d.substring(digitsBefore);
      digitsBefore--;
    }
    final formatted = format(text);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: _offsetAfterDigits(formatted, text, digitsBefore)),
    );
  }

  int _offsetAfterDigits(String formatted, String raw, int digits) {
    // A dropped 0 or 55 prefix shifts the digits; just go to the end then.
    if (_digits(raw).length != _digits(formatted).length) return formatted.length;
    if (digits == 0) return 0;
    var seen = 0;
    for (var i = 0; i < formatted.length; i++) {
      if (RegExp(r'\d').hasMatch(formatted[i]) && ++seen == digits) return i + 1;
    }
    return formatted.length;
  }
}

/// Money typed from the cents, always with two decimals; the cursor stays at the end.
class MoneyInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final formatted = formatMoneyDigits(newValue.text);
    return TextEditingValue(text: formatted, selection: TextSelection.collapsed(offset: formatted.length));
  }
}

/// Digits and one comma, with at most [decimals] decimal places.
TextInputFormatter decimalInputFormatter({int decimals = 2}) =>
    TextInputFormatter.withFunction((oldValue, newValue) {
      final text = newValue.text.replaceAll('.', ',');
      if (!RegExp('^\\d*(,\\d{0,$decimals})?\$').hasMatch(text)) return oldValue;
      return newValue.copyWith(text: text);
    });

/// The login takes an e-mail or a teacher's phone: digits are formatted as a phone, anything else is left alone.
class LoginInputFormatter extends TextInputFormatter {
  final _phone = DigitMaskFormatter(formatPhone);

  static bool _looksLikePhone(String text) => RegExp(r'^[\d\s()+-]*$').hasMatch(text);

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    if (_looksLikePhone(newValue.text)) return _phone.formatEditUpdate(oldValue, newValue);
    if (oldValue.text.contains('(') && _looksLikePhone(oldValue.text)) {
      // An e-mail that starts with digits: take back the phone formatting already added.
      final text = newValue.text.replaceAll(RegExp(r'[\s()]'), '').replaceAll(RegExp(r'-(?=\d)'), '');
      return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
    }
    return newValue;
  }
}

final phoneInputFormatters = [DigitMaskFormatter(formatPhone)];
final cpfInputFormatters = [DigitMaskFormatter(formatCpf)];
final cnpjInputFormatters = [DigitMaskFormatter(formatCnpj)];
final moneyInputFormatters = [MoneyInputFormatter()];
final digitsOnlyFormatters = [FilteringTextInputFormatter.digitsOnly];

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
