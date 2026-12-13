import 'package:escola_musica/domain/cnpj.dart';
import 'package:escola_musica/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('accepts a valid CNPJ, with or without the mask', () {
    expect(isValidCnpj('11222333000181'), isTrue);
    expect(isValidCnpj('11.222.333/0001-81'), isTrue);
  });

  test('refuses wrong check digits, repeated digits and wrong length', () {
    expect(isValidCnpj('11222333000180'), isFalse);
    expect(isValidCnpj('11111111111111'), isFalse);
    expect(isValidCnpj('1122233300018'), isFalse);
    expect(isValidCnpj(''), isFalse);
  });

  test('formats a CNPJ as it is typed', () {
    expect(formatCnpj('11'), '11');
    expect(formatCnpj('112223'), '11.222.3');
    expect(formatCnpj('112223330001'), '11.222.333/0001');
    expect(formatCnpj('11222333000181999'), '11.222.333/0001-81');
  });
}
