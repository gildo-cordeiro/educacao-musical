import 'package:escola_musica/domain/lessons.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _lesson({String time = '14:00:00', int duration = 60, String status = 'scheduled'}) => {
  'start_time': time,
  'duration_min': duration,
  'status': status,
};

void main() {
  test('names days near today and the weekday otherwise', () {
    final today = DateTime(2026, 12, 7, 15, 30);
    expect(dayLabel(DateTime(2026, 12, 7), today), 'Hoje');
    expect(dayLabel(DateTime(2026, 12, 8), today), 'Amanhã');
    expect(dayLabel(DateTime(2026, 12, 6), today), 'Ontem');
    expect(dayLabel(DateTime(2026, 12, 10), today), 'Quinta');
  });

  test('shows when the lesson starts and ends', () {
    expect(lessonTimeRange(_lesson()), '14:00 às 15:00');
    expect(lessonTimeRange(_lesson(time: '18:30:00', duration: 45)), '18:30 às 19:15');
  });

  test('lists students by name, with a placeholder for hidden ones', () {
    final lesson = {
      'attendance': [
        {'student': {'name': 'Caio'}},
        {'student': null},
        {'student': {'name': 'Bia'}},
      ],
    };
    expect(lessonStudents(lesson), ['Aluno', 'Bia', 'Caio']);
  });

  test('orders by time, then teacher', () {
    final lessons = <Map<String, dynamic>>[
      {'start_time': '15:00:00', 'teacher': {'name': 'Ana'}},
      {'start_time': '14:00:00', 'teacher': {'name': 'Beto'}},
      {'start_time': '14:00:00', 'teacher': {'name': 'Ana'}},
    ]..sort(compareLessons);
    expect(lessons.map((l) => '${l['start_time']} ${l['teacher']['name']}'),
        ['14:00:00 Ana', '14:00:00 Beto', '15:00:00 Ana']);
  });

  test('a holiday counts as given unless the lesson was cancelled', () {
    expect(lessonStatusLabel(_lesson(), holiday: false), isNull);
    expect(lessonStatusLabel(_lesson(), holiday: true), 'Feriado');
    expect(lessonStatusLabel(_lesson(status: 'cancelled'), holiday: true), 'Cancelada');
    expect(lessonStatusLabel(_lesson(status: 'held'), holiday: false), 'Dada');
  });
}
