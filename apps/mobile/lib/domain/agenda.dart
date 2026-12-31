import 'slots.dart';

/// Minutes since midnight of a PostgreSQL `time` such as "14:30:00".
int minutesOfDay(String time) {
  final [hour, minute, ...] = time.split(':').map(int.parse).toList();
  return hour * 60 + minute;
}

String slotKindLabel(Map<String, dynamic> slot) =>
    slot['kind'] == 'group' ? 'Grupo · ${takenSpots(slot)} de ${slot['capacity']} vagas' : 'Individual';
