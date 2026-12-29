import 'package:escola_musica/domain/agenda.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _slot({
  int weekday = 1,
  String time = '14:00:00',
  String kind = 'individual',
  int capacity = 1,
  List links = const [],
}) => {
  'weekday': weekday,
  'start_time': time,
  'duration_min': 60,
  'kind': kind,
  'capacity': capacity,
  'enrollment_slots': links,
};

Map<String, dynamic> _link(int id, String student, String instrument, {String status = 'active'}) => {
  'enrollment_id': id,
  'enrollment': {
    'status': status,
    'student': {'name': student},
    'instrument': {'name': instrument},
  },
};

void main() {
  test('minutesOfDay reads a PostgreSQL time', () {
    expect(minutesOfDay('00:00:00'), 0);
    expect(minutesOfDay('14:35:00'), 14 * 60 + 35);
  });

  test('agendaHours covers 8h to 21h, widened to fit early and late slots', () {
    expect(agendaHours([]), (8, 21));
    expect(agendaHours([_slot(time: '07:30:00'), _slot(time: '20:15:00')]), (7, 22));
    expect(agendaHours([_slot(time: '23:30:00')]), (8, 24));
  });

  test('agendaWeekdays shows Monday to Saturday, and Sunday only when used', () {
    expect(agendaWeekdays([_slot()]), [1, 2, 3, 4, 5, 6]);
    expect(agendaWeekdays([_slot(weekday: 0)]), [1, 2, 3, 4, 5, 6, 0]);
  });

  test('instruments and students come from active enrollments only', () {
    final slot = _slot(
      kind: 'group',
      capacity: 4,
      links: [
        _link(1, 'Bia', 'Violão'),
        _link(2, 'Caio', 'Violão'),
        _link(3, 'Duda', 'Canto'),
        _link(4, 'Eva', 'Bateria', status: 'ended'),
      ],
    );
    expect(slotInstruments(slot), ['Violão', 'Canto']);
    expect(slotStudents(slot), ['Bia', 'Caio', 'Duda']);
    expect(slotKindLabel(slot), 'Grupo · 3 de 4 vagas');
    expect(slotKindLabel(_slot()), 'Individual');
  });

  test('slotStatus tells free, individual, open group and full group apart', () {
    expect(slotStatus(_slot()), SlotStatus.free);
    expect(slotStatus(_slot(links: [_link(1, 'Ana', 'Violão', status: 'ended')])), SlotStatus.free);
    expect(slotStatus(_slot(links: [_link(1, 'Ana', 'Violão')])), SlotStatus.individual);
    expect(
      slotStatus(_slot(kind: 'group', capacity: 2, links: [_link(1, 'Ana', 'Violão')])),
      SlotStatus.groupOpen,
    );
    expect(
      slotStatus(_slot(kind: 'group', capacity: 2, links: [_link(1, 'Ana', 'Violão'), _link(2, 'Beto', 'Canto')])),
      SlotStatus.groupFull,
    );
  });
}
