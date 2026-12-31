import 'package:escola_musica/api/enrollments_mappers.dart';
import 'package:escola_musica/domain/student_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final apiEnrollment = {
    'id': 9,
    'studentId': 7,
    'studentName': 'Duda',
    'instrumentId': 2,
    'instrumentName': 'Violão',
    'teacherId': 11,
    'teacherName': 'Beto',
    'planId': 3,
    'planName': 'Comfort',
    'classesPerWeek': 2,
    'monthlyFee': 280.5,
    'startDate': '2027-03-01',
    'dueDay': 10,
    'status': 'active',
    'slots': [
      {'id': 40, 'weekday': 3, 'startTime': '15:00:00', 'durationMin': 60, 'roomName': 'Sala 1'},
      {'id': 41, 'weekday': 1, 'startTime': '09:30:00', 'durationMin': 60, 'roomName': 'Sala 2'},
    ],
  };

  test('an API enrollment keeps the ids the form edits and the names the list shows', () {
    final enrollment = enrollmentFromApi(apiEnrollment);

    expect(enrollment['student_id'], 7);
    expect(enrollment['instrument_id'], 2);
    expect(enrollment['teacher_id'], 11);
    expect(enrollment['plan_id'], 3);
    expect(enrollment['monthly_fee'], 280.5);
    expect(enrollment['due_day'], 10);
    expect(enrollment['student'], {'name': 'Duda'});
    expect(enrollment['plan'], {'name': 'Comfort'});
  });

  test('its slots keep their id for the form and their day and time for the list', () {
    final enrollment = enrollmentFromApi(apiEnrollment);

    expect([for (final link in enrollment['enrollment_slots']) link['slot_id']], [40, 41]);
    expect([for (final slot in enrollmentSlots(enrollment)) slot['weekday']], [1, 3]);
  });

  test('a teacher sees the enrollment without its fee', () {
    final enrollment = enrollmentFromApi({...apiEnrollment, 'monthlyFee': null});

    expect(enrollment['monthly_fee'], isNull);
  });
}
