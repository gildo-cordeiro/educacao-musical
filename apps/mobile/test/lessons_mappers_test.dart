import 'package:escola_musica/api/lessons_mappers.dart';
import 'package:escola_musica/domain/lessons.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final apiLesson = {
    'id': 10,
    'date': '2026-12-07',
    'startTime': '14:00',
    'durationMin': 60,
    'status': 'scheduled',
    'report': null,
    'roomId': 2,
    'roomName': 'Sala 1',
    'teacherId': 3,
    'teacherName': 'Ana',
    'makeupForDate': '2026-11-30',
    'movedFromDate': null,
    'movedToDate': null,
    'attendance': [
      {
        'studentId': 5,
        'studentName': 'Bia',
        'status': 'absent_makeup',
        'note': 'Gripe',
        'makeup': {'lessonId': 11, 'date': '2026-12-09', 'startTime': '15:00', 'roomId': 2},
      },
      {'studentId': 6, 'studentName': 'Caio', 'status': null, 'note': null, 'makeup': null},
    ],
  };

  test('an API lesson becomes the map the screens and domain functions read', () {
    final lesson = lessonFromApi(apiLesson);

    expect(lessonTimeRange(lesson), '14:00 às 15:00');
    expect(lesson['room']['name'], 'Sala 1');
    expect(lesson['teacher']['name'], 'Ana');
    expect(lesson['teacher_id'], 3);
    expect(lesson['moved_from_date'], isNull);
    expect(lesson['moved_to_date'], isNull);
    expect(lessonStudents(lesson), ['Bia', 'Caio']);
    expect(makeupForLabel(lesson), 'Reposição da aula de 30/11/2026');
    expect(lessonStatusLabel(lesson, holiday: false), isNull);
  });

  test('attendance rows carry the student, the saved mark and the note', () {
    final rows = attendanceRows(lessonFromApi(apiLesson));

    expect(rows.map((r) => r['student_id']), [5, 6]);
    expect(rows.first['status'], 'absent_makeup');
    expect(rows.first['note'], 'Gripe');
    expect(rows.last['note'], '');
    expect(unmarkedWarning(rows), 'Falta marcar a presença de 1 aluno.');
  });

  test('the make-up of an absence keeps where and when it was scheduled', () {
    final lesson = lessonFromApi(apiLesson);

    expect(lesson['attendance'][0]['makeup'], {
      'lesson_id': 11,
      'date': '2026-12-09',
      'start_time': '15:00',
      'room_id': 2,
    });
    expect(lesson['attendance'][1]['makeup'], isNull);
  });

  test('a lesson that is not a make-up has no origin', () {
    final lesson = lessonFromApi({...apiLesson, 'makeupForDate': null});

    expect(lesson['makeup_for'], isNull);
    expect(makeupForLabel(lesson), isNull);
  });

  test('a holiday keeps its date and optional name', () {
    expect(holidayFromApi({'date': '2026-12-25', 'name': null}), {'date': '2026-12-25', 'name': null});
  });
}
