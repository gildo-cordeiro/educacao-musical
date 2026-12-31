import 'package:escola_musica/api/students_mappers.dart';
import 'package:escola_musica/domain/student_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an API student becomes the map the screens read, with its guardian', () {
    final student = studentFromApi({
      'id': 4,
      'name': 'Bia Souza',
      'birthDate': '2015-03-02',
      'phone': null,
      'instagram': 'bia',
      'specialNeeds': 'TDAH',
      'active': true,
      'guardian': {'id': 9, 'name': 'Carla', 'phone': '84 99999-0000', 'cpf': null},
    });

    expect(student['birth_date'], '2015-03-02');
    expect(student['special_needs'], 'TDAH');
    expect(student['guardian'], {'id': 9, 'name': 'Carla', 'phone': '84 99999-0000', 'cpf': null});
  });

  test('a student without a guardian has none', () {
    final student = studentFromApi({'id': 1, 'name': 'Caio', 'active': false, 'guardian': null});

    expect(student['guardian'], isNull);
    expect(student['active'], false);
  });

  test('an API enrollment keeps what the profile shows, slots in week order', () {
    final enrollment = studentEnrollmentFromApi({
      'id': 3,
      'studentId': 4,
      'instrumentName': 'Teclado',
      'planName': 'Comfort',
      'teacherName': 'Ana',
      'monthlyFee': 120,
      'startDate': '2026-03-02',
      'dueDay': 10,
      'status': 'active',
      'slots': [
        {'id': 2, 'weekday': 3, 'startTime': '14:00', 'durationMin': 60, 'roomName': 'Sala 1'},
        {'id': 1, 'weekday': 1, 'startTime': '14:30', 'durationMin': 60, 'roomName': 'Sala 1'},
      ],
    });

    expect(enrollment['instrument']['name'], 'Teclado');
    expect(enrollment['teacher']['name'], 'Ana');
    expect(enrollmentSlots(enrollment).map((s) => s['weekday']), [1, 3]);
  });

  test('a lesson of the student keeps the mark, the note and whether it was a make-up', () {
    final attendance = studentAttendanceFromApi({
      'lessonId': 8,
      'date': '2026-11-16',
      'startTime': '14:00',
      'lessonStatus': 'held',
      'report': 'Escala',
      'teacherName': 'Ana',
      'attendance': 'present',
      'note': null,
      'makeup': true,
    });

    expect(attendance['status'], 'present');
    expect(attendance['lesson']['makeup'], true);
    expect(attendance['lesson']['teacher']['name'], 'Ana');
    expect(sortAttendance([attendance]).single, attendance);
  });
}
