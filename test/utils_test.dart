import 'package:escola_musica/utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('friendlyError passes through messages raised by our SQL', () {
    const error = PostgrestException(message: 'Só o dono pode cadastrar professores', code: 'P0001');
    expect(friendlyError(error), 'Só o dono pode cadastrar professores');
  });

  test('friendlyError hides other database messages', () {
    const error = PostgrestException(message: 'duplicate key value', code: '23505');
    expect(friendlyError(error), startsWith('Não foi possível salvar'));
  });

  test('emptyToNull trims and turns blanks into null', () {
    expect(emptyToNull('  '), isNull);
    expect(emptyToNull(' Ana '), 'Ana');
  });
}
