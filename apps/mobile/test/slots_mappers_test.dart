import 'package:escola_musica/api/slots_mappers.dart';
import 'package:escola_musica/domain/slots.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final apiSlot = {
    'id': 4,
    'teacherId': 2,
    'teacherName': 'Beto',
    'roomId': 1,
    'roomName': 'Sala 1',
    'weekday': 3,
    'startTime': '15:00:00',
    'durationMin': 45,
    'kind': 'group',
    'capacity': 3,
    'active': true,
    'students': [
      {'enrollmentId': 10, 'studentId': 7, 'studentName': 'Duda', 'instrumentName': 'Violão'},
      {'enrollmentId': 11, 'studentId': 8, 'studentName': 'Eli', 'instrumentName': 'Violão'},
    ],
  };

  test('an API slot keeps the columns and names the screens read', () {
    final slot = slotFromApi(apiSlot);

    expect(slot['teacher_id'], 2);
    expect(slot['teacher'], {'name': 'Beto'});
    expect(slot['room'], {'name': 'Sala 1'});
    expect(slot['start_time'], '15:00:00');
    expect(slot['duration_min'], 45);
  });

  test('its students are active enrollments the spots count understands', () {
    final slot = slotFromApi(apiSlot);

    expect([for (final e in activeEnrollments(slot)) e['student']['name']], ['Duda', 'Eli']);
    expect([for (final e in activeEnrollments(slot)) e['instrument']['name']], ['Violão', 'Violão']);
    expect(takenSpots(slot), 2);
    expect(takenSpots(slot, exceptEnrollmentId: 10), 1);
    expect(hasFreeSpot(slot), isTrue);
  });

  test('a slot without students is free', () {
    final slot = slotFromApi({...apiSlot, 'students': []});

    expect(takenSpots(slot), 0);
  });

  test('the request carries the duration, and leaves it out when there is none', () {
    final body = slotToApi(
      teacherId: 2,
      roomId: 1,
      weekday: 3,
      startTime: '15:00',
      durationMin: 90,
      kind: 'individual',
      capacity: 1,
      active: true,
    );

    expect(body, {
      'teacherId': 2,
      'roomId': 1,
      'weekday': 3,
      'startTime': '15:00',
      'durationMin': 90,
      'kind': 'individual',
      'capacity': 1,
      'active': true,
    });
    expect(
      slotToApi(
        teacherId: 2,
        roomId: 1,
        weekday: 3,
        startTime: '15:00',
        kind: 'individual',
        capacity: 1,
        active: true,
      ).containsKey('durationMin'),
      isFalse,
    );
  });
}
