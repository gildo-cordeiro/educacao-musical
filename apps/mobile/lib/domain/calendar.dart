import '../formatters.dart';
import 'agenda.dart';
import 'slots.dart';

enum CalendarView { day, week, month, list }

const maxPeriodDays = 31;

const _shortMonths = [
  'jan',
  'fev',
  'mar',
  'abr',
  'mai',
  'jun',
  'jul',
  'ago',
  'set',
  'out',
  'nov',
  'dez',
];
const _shortWeekdays = ['dom', 'seg', 'ter', 'qua', 'qui', 'sex', 'sáb'];

DateTime addDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Weekday of a date as slots store it: 0 is Sunday.
int slotWeekday(DateTime day) => day.weekday % 7;

/// Monday to Sunday of the week that holds [day].
List<DateTime> weekDaysOf(DateTime day) {
  final monday = addDays(dateOnly(day), 1 - day.weekday);
  return [for (var i = 0; i < 7; i++) addDays(monday, i)];
}

/// Whole weeks, Monday first, that cover the month of [day].
List<DateTime> monthGridDays(DateTime day) {
  final first = DateTime(day.year, day.month);
  final lead = first.weekday - 1;
  final last = DateTime(day.year, day.month + 1, 0);
  final total = ((lead + last.day) / 7).ceil() * 7;
  return [for (var i = 0; i < total; i++) addDays(first, i - lead)];
}

({DateTime from, DateTime to}) viewRange(CalendarView view, DateTime day) {
  switch (view) {
    case CalendarView.week:
      final days = weekDaysOf(day);
      return (from: days.first, to: days.last);
    case CalendarView.month:
      final days = monthGridDays(day);
      return (from: days.first, to: days.last);
    case CalendarView.day || CalendarView.list:
      return (from: dateOnly(day), to: dateOnly(day));
  }
}

/// The API lists at most [maxPeriodDays] days per call.
List<({DateTime from, DateTime to})> splitPeriod(
  DateTime from,
  DateTime to, {
  int maxDays = maxPeriodDays,
}) {
  final parts = <({DateTime from, DateTime to})>[];
  var start = dateOnly(from);
  final last = dateOnly(to);
  while (!start.isAfter(last)) {
    final end = addDays(start, maxDays - 1);
    parts.add((from: start, to: end.isBefore(last) ? end : last));
    start = addDays(start, maxDays);
  }
  return parts;
}

DateTime shiftView(CalendarView view, DateTime day, int direction) {
  switch (view) {
    case CalendarView.week:
      return addDays(day, 7 * direction);
    case CalendarView.month:
      final first = DateTime(day.year, day.month + direction);
      final lastDay = DateTime(first.year, first.month + 1, 0).day;
      return DateTime(
        first.year,
        first.month,
        day.day > lastDay ? lastDay : day.day,
      );
    case CalendarView.day || CalendarView.list:
      return addDays(day, direction);
  }
}

String shortDayTitle(DateTime day) =>
    '${_shortWeekdays[slotWeekday(day)]}, ${day.day} ${_shortMonths[day.month - 1]}';

String viewTitle(CalendarView view, DateTime day) {
  switch (view) {
    case CalendarView.month:
      return '${monthName(day)} ${day.year}';
    case CalendarView.week:
      final days = weekDaysOf(day);
      String short(DateTime d) => '${d.day} ${_shortMonths[d.month - 1]}';
      return '${short(days.first)} – ${short(days.last)}';
    case CalendarView.day || CalendarView.list:
      return shortDayTitle(day);
  }
}

/// "Quarta-feira, 30 de dezembro".
String dayHeading(DateTime day) {
  final weekday = weekdayName(slotWeekday(day));
  final name = slotWeekday(day) == 0 || slotWeekday(day) == 6
      ? weekday
      : '$weekday-feira';
  return '$name, ${day.day} de ${monthName(day)}';
}

String endTimeOf(String startTime, int durationMin) {
  final end = minutesOfDay(startTime) + durationMin;
  return formatHourMinute(end ~/ 60 % 24, end % 60);
}

/// "Toda quarta · 16:00 às 17:00".
String slotRule(Map<String, dynamic> slot) {
  final weekday = slot['weekday'] as int;
  final start = formatDbTime(slot['start_time']);
  final article = weekday == 0 || weekday == 6 ? 'Todo' : 'Toda';
  return '$article ${weekdayName(weekday).toLowerCase()} · $start às ${endTimeOf(start, (slot['duration_min'] as int?) ?? 60)}';
}

String firstName(String name) => name.trim().split(RegExp(r'\s+')).first;

sealed class CalendarEntry {
  const CalendarEntry({
    required this.date,
    required this.startTime,
    required this.durationMin,
  });

  final DateTime date;

  /// "HH:mm".
  final String startTime;
  final int durationMin;

  String get key;
  int get startMinutes => minutesOfDay(startTime);
  int get endMinutes => startMinutes + durationMin;
}

final class LessonEntry extends CalendarEntry {
  LessonEntry({
    required super.date,
    required super.startTime,
    required super.durationMin,
    required this.lesson,
    this.slot,
  });

  final Map<String, dynamic> lesson;

  /// The weekly slot the lesson came from, when it still exists.
  final Map<String, dynamic>? slot;

  @override
  String get key => 'lesson-${lesson['id']}';
}

final class FreeEntry extends CalendarEntry {
  FreeEntry({
    required super.date,
    required super.startTime,
    required super.durationMin,
    required this.slot,
  });

  final Map<String, dynamic> slot;

  @override
  String get key => 'slot-${slot['id']}-${toDbDate(date)}';
}

class CalendarFilters {
  const CalendarFilters({
    this.showFree = true,
    this.showInactive = false,
    this.hiddenTeachers = const {},
  });

  final bool showFree;
  final bool showInactive;
  final Set<int> hiddenTeachers;

  CalendarFilters copyWith({
    bool? showFree,
    bool? showInactive,
    Set<int>? hiddenTeachers,
  }) => CalendarFilters(
    showFree: showFree ?? this.showFree,
    showInactive: showInactive ?? this.showInactive,
    hiddenTeachers: hiddenTeachers ?? this.hiddenTeachers,
  );

  bool get hidesSomething =>
      !showFree || showInactive || hiddenTeachers.isNotEmpty;
}

Map<String, dynamic>? findSlot(
  Map<String, dynamic> lesson,
  List<Map<String, dynamic>> slots,
) {
  if (lesson['makeup_for'] != null) return null;
  final weekday = slotWeekday(DateTime.parse(lesson['date']));
  final start = formatDbTime(lesson['start_time']);
  for (final slot in slots) {
    if (slot['weekday'] == weekday &&
        slot['teacher_id'] == lesson['teacher_id'] &&
        formatDbTime(slot['start_time']) == start) {
      return slot;
    }
  }
  return null;
}

/// Lessons of [day], plus the free (or switched off) slots that have no student, when the filters ask for them.
List<CalendarEntry> buildEntries(
  DateTime day,
  List<Map<String, dynamic>> lessons,
  List<Map<String, dynamic>> slots, {
  required Set<String> holidays,
  required DateTime today,
  required CalendarFilters filters,
}) {
  final date = toDbDate(day);
  bool visible(Object? teacherId) =>
      !filters.hiddenTeachers.contains(teacherId);
  final entries = <CalendarEntry>[
    for (final lesson in lessons)
      if (lesson['date'] == date && visible(lesson['teacher_id']))
        LessonEntry(
          date: day,
          startTime: formatDbTime(lesson['start_time']),
          durationMin: lesson['duration_min'],
          lesson: lesson,
          slot: findSlot(lesson, slots),
        ),
  ];
  if (!filters.showFree && !filters.showInactive) return entries;
  if (holidays.contains(date) || day.isBefore(dateOnly(today))) return entries;
  final weekday = slotWeekday(day);
  for (final slot in slots) {
    if (slot['weekday'] != weekday ||
        !visible(slot['teacher_id']) ||
        activeEnrollments(slot).isNotEmpty) {
      continue;
    }
    if (slot['active'] == true ? !filters.showFree : !filters.showInactive) {
      continue;
    }
    entries.add(
      FreeEntry(
        date: day,
        startTime: formatDbTime(slot['start_time']),
        durationMin: (slot['duration_min'] as int?) ?? 60,
        slot: slot,
      ),
    );
  }
  return entries;
}

int compareEntries(CalendarEntry a, CalendarEntry b) {
  final byStart = a.startMinutes.compareTo(b.startMinutes);
  if (byStart != 0) return byStart;
  return _teacherOf(a).compareTo(_teacherOf(b));
}

String _teacherOf(CalendarEntry entry) => switch (entry) {
  LessonEntry(:final lesson) => lesson['teacher']['name'] as String? ?? '',
  FreeEntry(:final slot) => slot['teacher']['name'] as String? ?? '',
};

class PlacedEntry {
  PlacedEntry(this.entry, this.column, this.columns);

  final CalendarEntry entry;
  final int column;
  int columns;
}

/// Side-by-side columns for entries that overlap in time.
List<PlacedEntry> placeEntries(List<CalendarEntry> entries) {
  final sorted = [...entries]
    ..sort((a, b) {
      final byStart = a.startMinutes.compareTo(b.startMinutes);
      return byStart != 0 ? byStart : b.durationMin.compareTo(a.durationMin);
    });
  final placed = <PlacedEntry>[];
  var cluster = <PlacedEntry>[];
  var clusterEnd = 0;
  var columnEnds = <int>[];

  void close() {
    for (final item in cluster) {
      item.columns = columnEnds.length;
    }
    placed.addAll(cluster);
    cluster = [];
    columnEnds = [];
  }

  for (final entry in sorted) {
    final start = entry.startMinutes;
    final end = entry.endMinutes;
    if (cluster.isNotEmpty && start >= clusterEnd) close();
    var column = columnEnds.indexWhere((columnEnd) => columnEnd <= start);
    if (column == -1) {
      column = columnEnds.length;
      columnEnds.add(end);
    } else {
      columnEnds[column] = end;
    }
    cluster.add(PlacedEntry(entry, column, 1));
    clusterEnd = cluster.length == 1
        ? end
        : (end > clusterEnd ? end : clusterEnd);
  }
  close();
  return placed;
}

/// First and last hour lines of a day: 8h to 21h, widened to fit every entry.
(int, int) hourBounds(
  Iterable<CalendarEntry> entries, {
  int from = 8,
  int to = 21,
}) {
  for (final entry in entries) {
    final startHour = entry.startMinutes ~/ 60;
    final endHour = (entry.endMinutes + 59) ~/ 60;
    if (startHour < from) from = startHour;
    if (endHour > to) to = endHour;
  }
  return (from, to > 24 ? 24 : to);
}

bool hasEnded(CalendarEntry entry, DateTime now) {
  final end = DateTime(
    entry.date.year,
    entry.date.month,
    entry.date.day,
    0,
    entry.endMinutes,
  );
  return !end.isAfter(now);
}

bool dayHasClasses(DateTime day, List<Map<String, dynamic>> slots) {
  final weekday = slotWeekday(day);
  return slots.any(
    (s) =>
        s['active'] == true &&
        s['weekday'] == weekday &&
        activeEnrollments(s).isNotEmpty,
  );
}

/// The students of a lesson, or "Reposição · Name" for a make-up.
String lessonTitle(Map<String, dynamic> lesson) {
  final names = lessonStudentNames(lesson);
  if (lesson['makeup_for'] != null) {
    return 'Reposição · ${names.firstOrNull ?? 'aluno'}';
  }
  return names.isEmpty ? 'Sem alunos' : names.join(', ');
}

List<String> lessonStudentNames(Map<String, dynamic> lesson) => [
  for (final a in (lesson['attendance'] as List?) ?? const [])
    (a['student']?['name'] as String?) ?? 'Aluno',
];

/// "Cancelada", "Agendada", "A registrar", "Presente", "Faltou" or "Presença parcial".
String lessonSituation(Map<String, dynamic> lesson, DateTime today) {
  if (lesson['moved_to_date'] != null) return 'Movida';
  if (lesson['status'] == 'cancelled') return 'Cancelada';
  final rows = [...(lesson['attendance'] as List?) ?? const []];
  final marked = rows.where((r) => r['status'] != null).toList();
  if (marked.length < rows.length || rows.isEmpty) {
    return DateTime.parse(lesson['date']).isAfter(dateOnly(today))
        ? 'Agendada'
        : 'A registrar';
  }
  final absent = marked.where((r) => r['status'] != 'present').length;
  if (absent == 0) return 'Presente';
  if (absent == rows.length) return 'Faltou';
  return 'Presença parcial';
}

/// What the person who opened a lesson may do with it, from the profile's permissions and the lesson itself.
class LessonActions {
  const LessonActions({
    required this.record,
    required this.move,
    required this.cancel,
    required this.editSlot,
    required this.undoMove,
  });

  final bool record;
  final bool move;
  final bool cancel;
  final bool editSlot;
  final bool undoMove;
}

LessonActions lessonActions(
  LessonEntry entry, {
  required bool Function(String permission) can,
  required int? ownTeacherId,
  required DateTime now,
}) {
  final lesson = entry.lesson;
  final slot = entry.slot;
  final mine = ownTeacherId == null || lesson['teacher_id'] == ownTeacherId;
  final cancelled = lesson['status'] == 'cancelled';
  final movedAway = lesson['moved_to_date'] != null;
  final untouched =
      lesson['report'] == null &&
      ((lesson['attendance'] as List?) ?? const []).every(
        (a) => a['status'] == null,
      );
  final movable =
      (mine ? can('lessons_move_own') : can('lessons_move_others')) &&
      !cancelled &&
      !movedAway &&
      lesson['makeup_for'] == null &&
      untouched &&
      !hasEnded(entry, now);
  return LessonActions(
    record: can('attendance_record') && mine && !movedAway,
    move: movable,
    cancel: can('lessons_cancel') && mine && !movedAway,
    editSlot:
        slot != null &&
        can('slots_manage') &&
        (ownTeacherId == null || slot['teacher_id'] == ownTeacherId),
    undoMove: movedAway || lesson['moved_from_date'] != null,
  );
}

typedef TeacherChoice = ({int id, String name});

/// Teachers who have a slot or a lesson in what is loaded, by name.
List<TeacherChoice> teacherChoices(List<Map<String, dynamic>> slots, List<Map<String, dynamic>> lessons) {
  final byId = <int, String>{};
  for (final row in [...slots, ...lessons]) {
    byId[row['teacher_id'] as int] = row['teacher']['name'] as String;
  }
  return [for (final e in byId.entries) (id: e.key, name: e.value)]..sort((a, b) => a.name.compareTo(b.name));
}

Set<String> holidayDates(List<Map<String, dynamic>> holidays) => {for (final h in holidays) h['date'] as String};
