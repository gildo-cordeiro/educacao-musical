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

const attendanceLabels = {
  'present': 'Presente',
  'absent': 'Falta',
  'absent_makeup': 'Falta com reposição',
};

/// Why attendance can't be marked on this lesson yet, or null. The database enforces the same rules (migration 0015).
String? attendanceBlockedReason(Map<String, dynamic> lesson, {required bool holiday, required DateTime today}) {
  if (lesson['status'] == 'cancelled') return 'Aula cancelada: não há presença para marcar.';
  if (holiday) return 'Feriado: não há presença para marcar.';
  if (DateTime.parse(lesson['date'] as String).isAfter(dateOnly(today))) {
    return 'A presença pode ser marcada a partir do dia da aula.';
  }
  return null;
}

/// The lesson's students, by name, as the record screen edits them.
List<Map<String, dynamic>> attendanceRows(Map<String, dynamic> lesson) => [
  for (final a in (lesson['attendance'] as List?) ?? const [])
    {
      'student_id': a['student_id'],
      'name': (a['student']?['name'] as String?) ?? 'Aluno',
      'status': a['status'],
      'note': a['note'] ?? '',
    },
]..sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));

/// "Falta marcar a presença de 2 alunos." when some students are still unmarked.
String? unmarkedWarning(List<Map<String, dynamic>> rows) {
  final count = rows.where((r) => r['status'] == null).length;
  return switch (count) {
    0 => null,
    1 => 'Falta marcar a presença de 1 aluno.',
    _ => 'Falta marcar a presença de $count alunos.',
  };
}

/// "Reposição da aula de 30/11/2026" for a make-up lesson whose missed lesson was loaded, otherwise null.
String? makeupForLabel(Map<String, dynamic> lesson) {
  final date = lesson['makeup_for']?['date'] as String?;
  return date == null ? null : 'Reposição da aula de ${shortDateFormat.format(DateTime.parse(date))}';
}

/// The live make-ups of a lesson's absences, by the student who missed it.
Map<int, Map<String, dynamic>> makeupsByStudent(List<Map<String, dynamic>> makeups) => {
  for (final m in makeups)
    if (m['status'] != 'cancelled')
      for (final a in (m['attendance'] as List?) ?? const []) a['student_id'] as int: m,
};

/// "Terça, 08/12/2026 · 15:00 às 16:00 · Sala 1".
String makeupSummary(Map<String, dynamic> makeup) {
  final date = DateTime.parse(makeup['date'] as String);
  return '${weekdayOf(date)}, ${shortDateFormat.format(date)} · ${lessonTimeRange(makeup)} · ${makeup['room']['name']}';
}

/// A make-up can be moved or undone until something is recorded on it (migration 0018 enforces the same).
bool makeupEditable(Map<String, dynamic> makeup) =>
    makeup['status'] == 'scheduled' &&
    makeup['report'] == null &&
    ((makeup['attendance'] as List?) ?? const []).every((a) => a['status'] == null);
