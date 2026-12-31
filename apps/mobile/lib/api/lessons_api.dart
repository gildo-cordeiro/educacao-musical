import '../domain/calendar.dart';
import '../domain/lessons.dart';
import '../formatters.dart';
import '../main.dart';
import 'lessons_mappers.dart';

typedef LessonDay = ({List<Map<String, dynamic>> lessons, Map<String, dynamic>? holiday});

Future<LessonDay> loadLessonDay(DateTime day) async {
  final date = toDbDate(day);
  final body = await api.getJson('/lessons?from=$date&to=$date');
  final lessons = [for (final l in body['lessons'] as List) lessonFromApi(l as Map<String, dynamic>)]
    ..sort(compareLessons);
  final holidays = body['holidays'] as List;
  return (
    lessons: lessons,
    holiday: holidays.isEmpty ? null : holidayFromApi(holidays.first as Map<String, dynamic>),
  );
}

typedef LessonPeriod = ({List<Map<String, dynamic>> lessons, List<Map<String, dynamic>> holidays});

/// Lessons and holidays between [from] and [to], in as many calls as the API's 31-day limit needs.
Future<LessonPeriod> loadLessonPeriod(DateTime from, DateTime to) async {
  final bodies = await Future.wait([
    for (final part in splitPeriod(from, to)) api.getJson('/lessons?from=${toDbDate(part.from)}&to=${toDbDate(part.to)}'),
  ]);
  return (
    lessons: [
      for (final body in bodies)
        for (final l in body['lessons'] as List) lessonFromApi(l as Map<String, dynamic>),
    ]..sort((a, b) {
        final byDate = (a['date'] as String).compareTo(b['date'] as String);
        return byDate != 0 ? byDate : compareLessons(a, b);
      }),
    holidays: [
      for (final body in bodies)
        for (final h in body['holidays'] as List) holidayFromApi(h as Map<String, dynamic>),
    ],
  );
}

Future<void> moveLesson(int lessonId, String date, String startTime, int roomId) async {
  await api.postJson('/lessons/$lessonId/move', {'date': date, 'startTime': startTime, 'roomId': roomId});
}

Future<void> undoLessonMove(int lessonId) async {
  await api.deleteJson('/lessons/$lessonId/move');
}

Future<void> setLessonCancelled(int lessonId, bool cancelled) async {
  await api.putJson('/lessons/$lessonId/status', {'cancelled': cancelled});
}

Future<void> saveLessonRecord(int lessonId, String report, List<Map<String, dynamic>> attendance) async {
  await api.putJson('/lessons/$lessonId/record', {
    'report': report,
    'attendance': [
      for (final a in attendance) {'studentId': a['student_id'], 'status': a['status'], 'note': a['note']},
    ],
  });
}

Future<List<Map<String, dynamic>>> loadLessonMakeups(int lessonId, String lessonDate) async {
  final lesson = (await loadLessonsOf(lessonDate)).where((l) => l['id'] == lessonId).firstOrNull;
  if (lesson == null) return [];
  final refs = [
    for (final a in lesson['attendance'] as List)
      ?(a['makeup'] as Map<String, dynamic>?),
  ];
  final byDate = <String, List<Map<String, dynamic>>>{};
  for (final date in {for (final r in refs) r['date'] as String}) {
    byDate[date] = await loadLessonsOf(date);
  }
  return [
    for (final ref in refs)
      ?byDate[ref['date']]!.where((l) => l['id'] == ref['lesson_id']).firstOrNull,
  ];
}

Future<List<Map<String, dynamic>>> loadLessonsOf(String date) async {
  final body = await api.getJson('/lessons?from=$date&to=$date');
  return [for (final l in body['lessons'] as List) lessonFromApi(l as Map<String, dynamic>)];
}

Future<void> unscheduleLessonMakeup(int lessonId, int studentId) async {
  await api.deleteJson('/lessons/$lessonId/makeup/$studentId');
}

Future<void> scheduleMakeup(int lessonId, int studentId, String date, String startTime, int roomId) async {
  await api.postJson('/lessons/$lessonId/makeup', {
    'studentId': studentId,
    'date': date,
    'startTime': startTime,
    'roomId': roomId,
  });
}

Future<void> saveHoliday(DateTime date, String? name) async {
  await api.putJson('/holidays/${toDbDate(date)}', {'name': name});
}

Future<void> deleteHoliday(DateTime date) async {
  await api.deleteJson('/holidays/${toDbDate(date)}');
}
