import 'package:escola_musica/domain/agenda.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _slot({String kind = 'individual', int capacity = 1, List links = const []}) => {
  'kind': kind,
  'capacity': capacity,
  'enrollment_slots': links,
};

Map<String, dynamic> _link(int id, {String status = 'active'}) => {
  'enrollment_id': id,
  'enrollment': {'status': status},
};

void main() {
  test('minutesOfDay reads a PostgreSQL time', () {
    expect(minutesOfDay('00:00:00'), 0);
    expect(minutesOfDay('14:35:00'), 14 * 60 + 35);
  });

  test('slotKindLabel counts the spots taken by active enrollments only', () {
    final slot = _slot(kind: 'group', capacity: 4, links: [_link(1), _link(2), _link(3), _link(4, status: 'ended')]);
    expect(slotKindLabel(slot), 'Grupo · 3 de 4 vagas');
    expect(slotKindLabel(_slot()), 'Individual');
  });
}
