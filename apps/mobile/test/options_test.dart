import 'package:escola_musica/domain/options.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final rows = [
    {'id': 1, 'name': 'Ana', 'active': true},
    {'id': 2, 'name': 'Beto', 'active': false},
    {'id': 3, 'name': 'Caio', 'active': false},
  ];

  test('keeps only the active rows', () {
    expect(activeOrCurrent(rows).map((r) => r['id']), [1]);
  });

  test('keeps an inactive row that the record being edited already uses', () {
    expect(activeOrCurrent(rows, currentIds: [2]).map((r) => r['id']), [1, 2]);
  });

  test('ignores a missing current id', () {
    expect(activeOrCurrent(rows, currentIds: [null]).map((r) => r['id']), [1]);
  });

  test('keeps several current rows, as the slots of an enrollment', () {
    expect(activeOrCurrent(rows, currentIds: [2, 3]).map((r) => r['id']), [1, 2, 3]);
  });
}
