import 'slots.dart';

/// Minutes since midnight of a PostgreSQL `time` such as "14:30:00".
int minutesOfDay(String time) {
  final [hour, minute, ...] = time.split(':').map(int.parse).toList();
  return hour * 60 + minute;
}

/// First and last hour lines of the agenda: 8h to 21h, widened to fit every slot.
(int, int) agendaHours(Iterable<Map<String, dynamic>> slots, {int first = 8, int last = 21}) {
  for (final s in slots) {
    final start = minutesOfDay(s['start_time']);
    final end = start + ((s['duration_min'] as int?) ?? 60);
    if (start ~/ 60 < first) first = start ~/ 60;
    if ((end + 59) ~/ 60 > last) last = (end + 59) ~/ 60;
  }
  return (first, last > 24 ? 24 : last);
}

/// Monday to Saturday; Sunday only when a slot falls on it.
List<int> agendaWeekdays(Iterable<Map<String, dynamic>> slots) => [
  for (final d in weekdaysInOrder)
    if (d != 0 || slots.any((s) => s['weekday'] == 0)) d,
];

/// Instruments of the slot's active enrollments, without repeats.
List<String> slotInstruments(Map<String, dynamic> slot) => {
  for (final e in activeEnrollments(slot))
    if (e['instrument']?['name'] case final String name) name,
}.toList();

List<String> slotStudents(Map<String, dynamic> slot) => [
  for (final e in activeEnrollments(slot)) e['student']['name'] as String,
];

String slotKindLabel(Map<String, dynamic> slot) =>
    slot['kind'] == 'group' ? 'Grupo · ${takenSpots(slot)} de ${slot['capacity']} vagas' : 'Individual';

enum SlotStatus { free, individual, groupOpen, groupFull }

SlotStatus slotStatus(Map<String, dynamic> slot) {
  final taken = takenSpots(slot);
  if (taken == 0) return SlotStatus.free;
  if (slot['kind'] != 'group') return SlotStatus.individual;
  return hasFreeSpot(slot) ? SlotStatus.groupOpen : SlotStatus.groupFull;
}
