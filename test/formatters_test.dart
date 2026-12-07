import 'package:escola_musica/formatters.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseDecimal', () {
    test('accepts comma or dot as decimal separator', () {
      expect(parseDecimal('70,50'), 70.5);
      expect(parseDecimal('70.50'), 70.5);
      expect(parseDecimal(' 60 '), 60);
    });

    test('reads the thousands separator of Brazilian money', () {
      expect(parseDecimal('1.500,00'), 1500);
      expect(parseDecimal('12,5'), 12.5);
    });

    test('returns null for empty or invalid text', () {
      expect(parseDecimal(''), isNull);
      expect(parseDecimal(null), isNull);
      expect(parseDecimal('abc'), isNull);
    });
  });

  test('toDbDate keeps only the date part', () {
    expect(toDbDate(DateTime(2027, 2, 5, 14, 30)), '2027-02-05');
  });

  test('formatCurrency uses Brazilian format', () {
    expect(formatCurrency(1234.5), contains('1.234,50'));
  });

  test('formatDecimalInput uses a comma and two decimals', () {
    expect(formatDecimalInput(70), '70,00');
    expect(formatDecimalInput(60.5), '60,50');
    expect(formatDecimalInput(1500), '1.500,00');
  });

  test('formatDateTime shows date and time', () {
    expect(formatDateTime(DateTime(2027, 2, 5, 14, 30)), '05/02/2027 às 14:30');
  });

  test('formatSlotTime shows the weekday and the start time without seconds', () {
    expect(formatSlotTime({'weekday': 1, 'start_time': '14:00:00'}), 'Segunda 14:00');
    expect(formatSlotTime({'weekday': 0, 'start_time': '09:30:00'}), 'Domingo 09:30');
    expect(formatHourMinute(7, 5), '07:05');
  });

  test('formatMonth and addMonths cross the year', () {
    expect(formatMonth(DateTime(2027, 3)), 'Março de 2027');
    expect(addMonths(DateTime(2026, 12), 1), DateTime(2027, 1));
    expect(addMonths(DateTime(2027, 1), -1), DateTime(2026, 12));
    expect(monthStart(DateTime(2027, 3, 31, 22)), DateTime(2027, 3));
  });

  test('formatPercentInput drops needless decimals', () {
    expect(formatPercentInput(50), '50');
    expect(formatPercentInput(50.0), '50');
    expect(formatPercentInput(12.5), '12,5');
  });

  group('formatPhone', () {
    test('formats as far as it has been typed', () {
      expect(formatPhone(''), '');
      expect(formatPhone('8'), '(8');
      expect(formatPhone('84'), '(84');
      expect(formatPhone('849'), '(84) 9');
      expect(formatPhone('849999'), '(84) 9999');
      expect(formatPhone('8499990'), '(84) 9999-0');
      expect(formatPhone('8433330000'), '(84) 3333-0000');
      expect(formatPhone('84999990000'), '(84) 99999-0000');
    });

    test('drops a leading 0 or country code and extra digits', () {
      expect(formatPhone('+55 84 99999-0000'), '(84) 99999-0000');
      expect(formatPhone('084999990000'), '(84) 99999-0000');
      expect(formatPhone('849999900001'), '(84) 99999-0000');
    });
  });

  test('formatStoredPhone formats Brazilian phones and keeps anything else', () {
    expect(formatStoredPhone('84999990000'), '(84) 99999-0000');
    expect(formatStoredPhone('5584999990000'), '(84) 99999-0000');
    expect(formatStoredPhone('9999-0000'), '9999-0000');
    expect(formatStoredPhone(null), '');
  });

  test('formatCpf formats as far as it has been typed', () {
    expect(formatCpf('123'), '123');
    expect(formatCpf('1234'), '123.4');
    expect(formatCpf('1234567'), '123.456.7');
    expect(formatCpf('1234567890'), '123.456.789-0');
    expect(formatCpf('123456789099'), '123.456.789-09');
  });

  test('formatMoneyDigits fills from the cents', () {
    expect(formatMoneyDigits(''), '');
    expect(formatMoneyDigits('0'), '');
    expect(formatMoneyDigits('5'), '0,05');
    expect(formatMoneyDigits('150'), '1,50');
    expect(formatMoneyDigits('150000'), '1.500,00');
    expect(formatMoneyDigits('1.500,005'), '15.000,05');
  });

  group('input formatters', () {
    TextEditingValue type(TextInputFormatter f, String old, String text, [int? cursor]) => f.formatEditUpdate(
          TextEditingValue(text: old, selection: TextSelection.collapsed(offset: old.length)),
          TextEditingValue(text: text, selection: TextSelection.collapsed(offset: cursor ?? text.length)),
        );

    test('phone keeps the cursor after the digit typed', () {
      final f = DigitMaskFormatter(formatPhone);
      expect(type(f, '(84) 9999', '(84) 99999').text, '(84) 9999-9');
      final middle = type(f, '(84) 9999-0000', '(84) 19999-0000', 6);
      expect(middle.text, '(84) 19999-0000');
      expect(middle.selection.end, 6);
    });

    test('backspace over a separator deletes the digit before it', () {
      final f = DigitMaskFormatter(formatPhone);
      final result = f.formatEditUpdate(
        const TextEditingValue(text: '(84) 9999-0', selection: TextSelection.collapsed(offset: 10)),
        const TextEditingValue(text: '(84) 99990', selection: TextSelection.collapsed(offset: 9)),
      );
      expect(result.text, '(84) 9990');
      expect(result.selection.end, 8);
    });

    test('money ignores letters and fills from the cents', () {
      expect(type(MoneyInputFormatter(), '1,50', '1,505').text, '15,05');
      expect(type(MoneyInputFormatter(), '1,50', '1,5').text, '0,15');
    });

    test('decimal takes one comma and two decimals', () {
      final f = decimalInputFormatter();
      expect(type(f, '12', '12.').text, '12,');
      expect(type(f, '12,5', '12,55').text, '12,55');
      expect(type(f, '12,55', '12,555').text, '12,55');
      expect(type(f, '12', '12a').text, '12');
    });

    test('login formats a phone and leaves an e-mail alone', () {
      final f = LoginInputFormatter();
      expect(type(f, '(84) 9999', '(84) 99999').text, '(84) 9999-9');
      expect(type(f, 'dono@escola', 'dono@escola.').text, 'dono@escola.');
      expect(type(f, '(12', '(12a').text, '12a');
      expect(type(f, '', 'ana-2@escola.com').text, 'ana-2@escola.com', reason: 'a pasted e-mail');
    });
  });
}
