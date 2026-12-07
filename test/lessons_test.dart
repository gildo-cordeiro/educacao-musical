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

  group('attendance', () {
    final today = DateTime(2026, 12, 7, 20, 15);
    Map<String, dynamic> on(String date, {String status = 'scheduled'}) => {'date': date, 'status': status};

    test('can be marked from the lesson day on', () {
      expect(attendanceBlockedReason(on('2026-12-07'), holiday: false, today: today), isNull);
      expect(attendanceBlockedReason(on('2026-11-30'), holiday: false, today: today), isNull);
      expect(attendanceBlockedReason(on('2026-12-08'), holiday: false, today: today),
          'A presença pode ser marcada a partir do dia da aula.');
    });

    test('not on a cancelled lesson or a holiday', () {
      expect(attendanceBlockedReason(on('2026-12-07', status: 'cancelled'), holiday: true, today: today),
          'Aula cancelada: não há presença para marcar.');
      expect(attendanceBlockedReason(on('2026-12-07'), holiday: true, today: today),
          'Feriado: não há presença para marcar.');
    });

    test('rows are sorted by name and keep what was saved', () {
      final rows = attendanceRows({
        'attendance': [
          {'student_id': 2, 'status': null, 'note': null, 'student': {'name': 'Caio'}},
          {'student_id': 1, 'status': 'present', 'note': 'Ótimo', 'student': {'name': 'Bia'}},
          {'student_id': 3, 'status': 'absent', 'note': null, 'student': null},
        ],
      });
      expect(rows.map((r) => r['name']), ['Aluno', 'Bia', 'Caio']);
      expect(rows[1], {'student_id': 1, 'name': 'Bia', 'status': 'present', 'note': 'Ótimo'});
      expect(rows[2]['note'], '');
    });

    test('warns about unmarked students', () {
      expect(unmarkedWarning([{'status': 'present'}]), isNull);
      expect(unmarkedWarning([{'status': null}, {'status': 'absent'}]), 'Falta marcar a presença de 1 aluno.');
      expect(unmarkedWarning([{'status': null}, {'status': null}]), 'Falta marcar a presença de 2 alunos.');
    });
  });

  group('make-ups', () {
    Map<String, dynamic> makeup({String status = 'scheduled', String? report, String? mark}) => {
      'id': 9,
      'date': '2026-12-08',
      'start_time': '15:00:00',
      'duration_min': 60,
      'status': status,
      'report': report,
      'room': {'name': 'Sala 1'},
      'attendance': [
        {'student_id': 2, 'status': mark},
      ],
    };

    test('labels a make-up with the missed lesson\'s date', () {
      expect(makeupForLabel({'makeup_for': {'date': '2026-11-30'}}), 'Reposição da aula de 30/11/2026');
      expect(makeupForLabel({'makeup_for': null}), isNull);
    });

    test('finds the live make-up of each student', () {
      final live = makeup();
      expect(makeupsByStudent([makeup(status: 'cancelled'), live]), {2: live});
      expect(makeupsByStudent([]), isEmpty);
    });

    test('summarizes day, time and room', () {
      expect(makeupSummary(makeup()), 'Terça, 08/12/2026 · 15:00 às 16:00 · Sala 1');
    });

    test('can be moved only before anything is recorded', () {
      expect(makeupEditable(makeup()), isTrue);
      expect(makeupEditable(makeup(mark: 'present')), isFalse);
      expect(makeupEditable(makeup(report: 'Escalas')), isFalse);
      expect(makeupEditable(makeup(status: 'held')), isFalse);
    });
  });
}
