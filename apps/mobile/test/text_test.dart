import 'package:escola_musica/domain/text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('foldAccents lowercases and drops accents', () {
    expect(foldAccents('João Conceição'), 'joao conceicao');
    expect(foldAccents('ÁLVARO'), 'alvaro');
  });
}
