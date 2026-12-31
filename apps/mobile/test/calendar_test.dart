import 'package:escola_musica/domain/calendar.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _lesson(
  int id,
  String date,
  String time, {
  int teacher = 1,
  int duration = 60,
  String status = 'scheduled',
  String? report,
  String? makeupFor,
  String? movedFrom,
  String? movedTo,
  List<String?> marks = const [null],
}) => {
  'id': id,
  'date': date,
  'start_time': time,
  'duration_min': duration,
  'status': status,
  'report': report,
  'teacher_id': teacher,
  'teacher': {'name': teacher == 1 ? 'Ana' : 'Beto'},
  'room': {'name': 'Sala 1'},
  'makeup_for': makeupFor == null ? null : {'date': makeupFor},
  'moved_from_date': movedFrom,
  'moved_to_date': movedTo,
  'attendance': [
    for (final (i, mark) in marks.indexed) {'student_id': i, 'status': mark, 'student': {'name': 'Aluno $i'}},
  ],
};

Map<String, dynamic> _slot(
  int id,
  int weekday,
  String time, {
  int teacher = 1,
  bool active = true,
  bool taken = false,
}) => {
  'id': id,
  'teacher_id': teacher,
  'weekday': weekday,
  'start_time': time,
  'duration_min': 60,
  'kind': 'individual',
  'capacity': 1,
  'active': active,
  'teacher': {'name': teacher == 1 ? 'Ana' : 'Beto'},
  'room': {'name': 'Sala 1'},
  'enrollment_slots': [
    if (taken) {'enrollment_id': id, 'enrollment': {'status': 'active'}},
  ],
};

void main() {
  final wednesday = DateTime(2026, 12, 30);

  group('periods', () {
    test('a week runs Monday to Sunday', () {
      final days = weekDaysOf(wednesday);
      expect(days.first, DateTime(2026, 12, 28));
      expect(days.last, DateTime(2027, 1, 3));
      expect(days, hasLength(7));
    });

    test('a month grid covers whole weeks, Monday first', () {
      final days = monthGridDays(wednesday);
      expect(days.first, DateTime(2026, 11, 30));
      expect(days.last, DateTime(2027, 1, 3));
      expect(days.length % 7, 0);
    });

    test('the range of each view', () {
      expect(viewRange(CalendarView.day, wednesday), (from: wednesday, to: wednesday));
      expect(viewRange(CalendarView.list, wednesday), (from: wednesday, to: wednesday));
      expect(viewRange(CalendarView.week, wednesday), (from: DateTime(2026, 12, 28), to: DateTime(2027, 1, 3)));
      expect(viewRange(CalendarView.month, wednesday), (from: DateTime(2026, 11, 30), to: DateTime(2027, 1, 3)));
    });

    test('a period longer than the API limit is split in calls of at most 31 days', () {
      final parts = splitPeriod(DateTime(2026, 11, 30), DateTime(2027, 1, 3));
      expect(parts, [
        (from: DateTime(2026, 11, 30), to: DateTime(2026, 12, 30)),
        (from: DateTime(2026, 12, 31), to: DateTime(2027, 1, 3)),
      ]);
      expect(splitPeriod(wednesday, wednesday), [(from: wednesday, to: wednesday)]);
    });

    test('shifting by month keeps the day, or the last day of a shorter month', () {
      expect(shiftView(CalendarView.month, DateTime(2026, 1, 31), 1), DateTime(2026, 2, 28));
      expect(shiftView(CalendarView.month, DateTime(2026, 12, 15), 1), DateTime(2027, 1, 15));
      expect(shiftView(CalendarView.week, wednesday, -1), DateTime(2026, 12, 23));
      expect(shiftView(CalendarView.day, wednesday, 1), DateTime(2026, 12, 31));
    });

    test('titles', () {
      expect(viewTitle(CalendarView.day, wednesday), 'qua, 30 dez');
      expect(viewTitle(CalendarView.week, wednesday), '28 dez – 3 jan');
      expect(viewTitle(CalendarView.month, wednesday), 'dezembro 2026');
      expect(dayHeading(wednesday), 'Quarta-feira, 30 de dezembro');
      expect(dayHeading(DateTime(2026, 12, 26)), 'Sábado, 26 de dezembro');
    });

    test('end time and the fixed slot rule', () {
      expect(endTimeOf('16:00', 60), '17:00');
      expect(endTimeOf('16:30', 45), '17:15');
      expect(slotRule(_slot(1, 3, '16:00:00')), 'Toda quarta · 16:00 às 17:00');
      expect(slotRule(_slot(1, 6, '09:00:00')), 'Todo sábado · 09:00 às 10:00');
    });
  });

  group('entries', () {
    const open = CalendarFilters();
    Set<String> noHolidays = {};

    List<CalendarEntry> build(
      List<Map<String, dynamic>> lessons,
      List<Map<String, dynamic>> slots, {
      DateTime? day,
      Set<String>? holidays,
      CalendarFilters filters = open,
      int? freeOnlyFor,
    }) => buildEntries(
      day ?? wednesday,
      lessons,
      slots,
      holidays: holidays ?? noHolidays,
      today: wednesday,
      filters: filters,
      freeOnlyFor: freeOnlyFor,
    );

    test('lessons of the day come with the slot they came from', () {
      final slot = _slot(1, 3, '16:00:00', taken: true);
      final entries = build([_lesson(1, '2026-12-30', '16:00'), _lesson(2, '2026-12-29', '16:00')], [slot]);

      expect(entries, hasLength(1));
      final entry = entries.single as LessonEntry;
      expect(entry.slot, slot);
      expect(entry.startTime, '16:00');
      expect(entry.endMinutes, 17 * 60);
    });

    test('a make-up lesson has no slot', () {
      final entries = build([_lesson(1, '2026-12-30', '16:00', makeupFor: '2026-12-23')], [_slot(1, 3, '16:00:00', taken: true)]);
      expect((entries.single as LessonEntry).slot, isNull);
    });

    test('a teacher sees as free only their own slots without students', () {
      final slots = [_slot(1, 3, '15:00:00'), _slot(2, 3, '16:00:00', teacher: 2)];
      final entries = build([], slots, freeOnlyFor: 1);

      expect(entries, hasLength(1));
      expect((entries.single as FreeEntry).slot, slots.first);
      expect(build([], slots), hasLength(2));
    });

    test('slots without students show as free, unless the day is a holiday or already past', () {
      final slots = [_slot(1, 3, '15:00:00'), _slot(2, 3, '16:00:00', taken: true), _slot(3, 4, '15:00:00')];

      expect(build([], slots).single, isA<FreeEntry>());
      expect(build([], slots, holidays: {'2026-12-30'}), isEmpty);
      expect(build([], slots, day: DateTime(2026, 12, 23)), isEmpty);
    });

    test('switched off slots show only when asked', () {
      final slots = [_slot(1, 3, '15:00:00', active: false)];

      expect(build([], slots), isEmpty);
      expect(build([], slots, filters: const CalendarFilters(showFree: false, showInactive: true)), hasLength(1));
    });

    test('hidden teachers disappear from lessons and free slots', () {
      final slots = [_slot(1, 3, '15:00:00', teacher: 2)];
      final lessons = [_lesson(1, '2026-12-30', '16:00', teacher: 2), _lesson(2, '2026-12-30', '17:00')];

      final entries = build(lessons, slots, filters: const CalendarFilters(hiddenTeachers: {2}));

      expect(entries.map((e) => e.key), ['lesson-2']);
    });

    test('free slots stay out when the filter turns them off', () {
      expect(build([], [_slot(1, 3, '15:00:00')], filters: const CalendarFilters(showFree: false)), isEmpty);
    });

    test('entries are ordered by time, then teacher', () {
      final entries = build(
        [_lesson(1, '2026-12-30', '17:00'), _lesson(2, '2026-12-30', '16:00', teacher: 2), _lesson(3, '2026-12-30', '16:00')],
        [],
      )..sort(compareEntries);
      expect(entries.map((e) => e.key), ['lesson-3', 'lesson-2', 'lesson-1']);
    });

    test('teacherChoices lists teachers of slots and lessons once, by name', () {
      final choices = teacherChoices([_slot(1, 3, '15:00:00', teacher: 2)], [_lesson(1, '2026-12-30', '16:00')]);
      expect(choices, [(id: 1, name: 'Ana'), (id: 2, name: 'Beto')]);
    });
  });

  group('layout', () {
    CalendarEntry entry(int id, String time, {int duration = 60}) => LessonEntry(
      date: wednesday,
      startTime: time,
      durationMin: duration,
      lesson: _lesson(id, '2026-12-30', time, duration: duration),
    );

    test('overlapping entries share the width, side by side', () {
      final placed = placeEntries([entry(1, '16:00'), entry(2, '16:00'), entry(3, '17:00')]);

      final byId = {for (final p in placed) p.entry.key: p};
      expect(byId['lesson-1']!.columns, 2);
      expect(byId['lesson-2']!.columns, 2);
      expect({byId['lesson-1']!.column, byId['lesson-2']!.column}, {0, 1});
      expect(byId['lesson-3']!.columns, 1);
      expect(byId['lesson-3']!.column, 0);
    });

    test('a long entry holds its column while shorter ones follow', () {
      final placed = placeEntries([entry(1, '16:00', duration: 120), entry(2, '16:00'), entry(3, '17:00')]);
      final byId = {for (final p in placed) p.entry.key: p};

      expect(byId['lesson-1']!.columns, 2);
      expect(byId['lesson-3']!.column, isNot(byId['lesson-1']!.column));
    });

    test('hours run from 8h to 21h, widened to fit every entry', () {
      expect(hourBounds([]), (8, 21));
      expect(hourBounds([entry(1, '07:30'), entry(2, '20:15')]), (7, 22));
      expect(hourBounds([entry(1, '23:30')]), (8, 24));
    });

    test('an entry has ended once its last minute has passed', () {
      final e = entry(1, '16:00');
      expect(hasEnded(e, DateTime(2026, 12, 30, 16, 59)), isFalse);
      expect(hasEnded(e, DateTime(2026, 12, 30, 17)), isTrue);
    });
  });

  group('lessons', () {
    final today = wednesday;

    test('situation', () {
      expect(lessonSituation(_lesson(1, '2026-12-30', '16:00', status: 'cancelled'), today), 'Cancelada');
      expect(lessonSituation(_lesson(1, '2026-12-30', '16:00', movedTo: '2026-12-31'), today), 'Movida');
      expect(lessonSituation(_lesson(1, '2026-12-31', '16:00'), today), 'Agendada');
      expect(lessonSituation(_lesson(1, '2026-12-30', '16:00'), today), 'A registrar');
      expect(lessonSituation(_lesson(1, '2026-12-30', '16:00', marks: ['present', 'present']), today), 'Presente');
      expect(lessonSituation(_lesson(1, '2026-12-30', '16:00', marks: ['absent', 'absent_makeup']), today), 'Faltou');
      expect(lessonSituation(_lesson(1, '2026-12-30', '16:00', marks: ['present', 'absent']), today), 'Presença parcial');
      expect(lessonSituation(_lesson(1, '2026-12-30', '16:00', marks: ['present', null]), today), 'A registrar');
    });

    test('title names the students, or the make-up', () {
      expect(lessonTitle(_lesson(1, '2026-12-30', '16:00', marks: [null, null])), 'Aluno 0, Aluno 1');
      expect(lessonTitle(_lesson(1, '2026-12-30', '16:00', makeupFor: '2026-12-23')), 'Reposição · Aluno 0');
      expect(lessonTitle(_lesson(1, '2026-12-30', '16:00', marks: [])), 'Sem alunos');
    });

    LessonActions actions(
      Map<String, dynamic> lesson, {
      Set<String>? granted,
      int? ownTeacherId,
      DateTime? now,
      Map<String, dynamic>? slot,
    }) => lessonActions(
      LessonEntry(date: DateTime.parse(lesson['date']), startTime: '16:00', durationMin: 60, lesson: lesson, slot: slot),
      can: (p) => granted == null || granted.contains(p),
      ownTeacherId: ownTeacherId,
      now: now ?? DateTime(2026, 12, 30, 9),
    );

    test('the owner can do everything with a lesson that has not happened', () {
      final a = actions(_lesson(1, '2026-12-30', '16:00'), slot: _slot(1, 3, '16:00:00', taken: true));

      expect(a.record, isTrue);
      expect(a.move, isTrue);
      expect(a.cancel, isTrue);
      expect(a.editSlot, isTrue);
      expect(a.undoMove, isFalse);
    });

    test('a lesson already given, recorded, cancelled, a make-up or moved away cannot be moved', () {
      expect(actions(_lesson(1, '2026-12-30', '16:00'), now: DateTime(2026, 12, 30, 17)).move, isFalse);
      expect(actions(_lesson(1, '2026-12-30', '16:00', report: 'ok')).move, isFalse);
      expect(actions(_lesson(1, '2026-12-30', '16:00', marks: ['present'])).move, isFalse);
      expect(actions(_lesson(1, '2026-12-30', '16:00', status: 'cancelled')).move, isFalse);
      expect(actions(_lesson(1, '2026-12-30', '16:00', makeupFor: '2026-12-23')).move, isFalse);
      expect(actions(_lesson(1, '2026-12-30', '16:00', movedTo: '2026-12-31')).move, isFalse);
    });

    test('a lesson moved away or moved here can be put back', () {
      expect(actions(_lesson(1, '2026-12-30', '16:00', movedTo: '2026-12-31')).undoMove, isTrue);
      expect(actions(_lesson(1, '2026-12-30', '16:00', movedFrom: '2026-12-29')).undoMove, isTrue);
    });

    test('putting a lesson back needs the permission to move it', () {
      final moved = _lesson(1, '2026-12-30', '16:00', movedTo: '2026-12-31');
      final theirs = _lesson(2, '2026-12-30', '16:00', teacher: 2, movedTo: '2026-12-31');

      expect(actions(moved, granted: {}, ownTeacherId: 1).undoMove, isFalse);
      expect(actions(moved, granted: {'lessons_move_own'}, ownTeacherId: 1).undoMove, isTrue);
      expect(actions(theirs, granted: {'lessons_move_own'}, ownTeacherId: 1).undoMove, isFalse);
      expect(actions(theirs, granted: {'lessons_move_others'}, ownTeacherId: 1).undoMove, isTrue);
    });

    test('a teacher cannot cancel a lesson that was moved here, the owner can', () {
      final moved = _lesson(1, '2026-12-30', '16:00', movedFrom: '2026-12-29');

      expect(actions(moved, granted: {'lessons_cancel'}, ownTeacherId: 1).cancel, isFalse);
      expect(actions(moved).cancel, isTrue);
    });

    test('a teacher does only what was allowed, and others\' lessons need their own permission', () {
      final mine = _lesson(1, '2026-12-30', '16:00');
      final theirs = _lesson(2, '2026-12-30', '16:00', teacher: 2);

      expect(actions(mine, granted: {}, ownTeacherId: 1).record, isFalse);
      expect(actions(mine, granted: {'attendance_record'}, ownTeacherId: 1).record, isTrue);
      expect(actions(theirs, granted: {'attendance_record'}, ownTeacherId: 1).record, isFalse);
      expect(actions(mine, granted: {'lessons_move_own'}, ownTeacherId: 1).move, isTrue);
      expect(actions(theirs, granted: {'lessons_move_own'}, ownTeacherId: 1).move, isFalse);
      expect(actions(theirs, granted: {'lessons_move_others'}, ownTeacherId: 1).move, isTrue);
      expect(actions(mine, granted: {}, ownTeacherId: 1).cancel, isFalse);
      expect(actions(mine, granted: {'lessons_cancel'}, ownTeacherId: 1).cancel, isTrue);
    });

    test('a teacher edits only their own slots, and only when allowed', () {
      final slot = _slot(1, 3, '16:00:00', taken: true);
      final other = _slot(2, 3, '16:00:00', teacher: 2, taken: true);
      final lesson = _lesson(1, '2026-12-30', '16:00');

      expect(actions(lesson, granted: {'slots_manage'}, ownTeacherId: 1, slot: slot).editSlot, isTrue);
      expect(actions(lesson, granted: {'slots_manage'}, ownTeacherId: 1, slot: other).editSlot, isFalse);
      expect(actions(lesson, granted: {}, ownTeacherId: 1, slot: slot).editSlot, isFalse);
      expect(actions(lesson, granted: {'slots_manage'}, ownTeacherId: 1).editSlot, isFalse);
    });
  });
}
