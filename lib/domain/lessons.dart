import '../formatters.dart';

/// "Hoje", "Amanhã" and "Ontem" near [today], otherwise the weekday.
String dayLabel(DateTime day, DateTime today) {
  final diff = dateOnly(day).difference(dateOnly(today)).inDays;
  return switch (diff) {
    0 => 'Hoje',
    1 => 'Amanhã',
    -1 => 'Ontem',
    _ => weekdayOf(day),
  };
}

/// "14:00 às 15:00" from a lesson's `start_time` and `duration_min`.
String lessonTimeRange(Map<String, dynamic> lesson) {
  final parts = (lesson['start_time'] as String).split(':');
  final start = int.parse(parts[0]) * 60 + int.parse(parts[1]);
  final end = start + (lesson['duration_min'] as int);
  return '${formatHourMinute(start ~/ 60, start % 60)} às ${formatHourMinute(end ~/ 60 % 24, end % 60)}';
}

/// A student whose enrollment has ended is hidden from teachers by RLS, so the name can be missing.
List<String> lessonStudents(Map<String, dynamic> lesson) => [
  for (final a in (lesson['attendance'] as List?) ?? const []) (a['student']?['name'] as String?) ?? 'Aluno',
]..sort();

int compareLessons(Map<String, dynamic> a, Map<String, dynamic> b) {
  final byTime = (a['start_time'] as String).compareTo(b['start_time'] as String);
  return byTime != 0 ? byTime : (a['teacher']?['name'] ?? '').compareTo(b['teacher']?['name'] ?? '');
}

/// A holiday counts as a lesson given (the monthly fee doesn't change), unless the owner cancelled it.
String? lessonStatusLabel(Map<String, dynamic> lesson, {required bool holiday}) => switch (lesson['status']) {
  'cancelled' => 'Cancelada',
  _ when holiday => 'Feriado',
  'held' => 'Dada',
  _ => null,
};
