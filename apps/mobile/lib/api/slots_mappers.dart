Map<String, dynamic> slotFromApi(Map<String, dynamic> slot) => {
  'id': slot['id'],
  'teacher_id': slot['teacherId'],
  'room_id': slot['roomId'],
  'weekday': slot['weekday'],
  'start_time': slot['startTime'],
  'duration_min': slot['durationMin'],
  'kind': slot['kind'],
  'capacity': slot['capacity'],
  'active': slot['active'],
  'teacher': {'name': slot['teacherName']},
  'room': {'name': slot['roomName']},
  'enrollment_slots': [
    for (final student in slot['students'] as List)
      {
        'enrollment_id': (student as Map<String, dynamic>)['enrollmentId'],
        'enrollment': {
          'status': 'active',
          'student': {'name': student['studentName']},
          'instrument': {'name': student['instrumentName']},
        },
      },
  ],
};

Map<String, dynamic> slotToApi({
  required int teacherId,
  required int roomId,
  required int weekday,
  required String startTime,
  required String kind,
  required int capacity,
  required bool active,
  int? durationMin,
}) => {
  'teacherId': teacherId,
  'roomId': roomId,
  'weekday': weekday,
  'startTime': startTime,
  'durationMin': ?durationMin,
  'kind': kind,
  'capacity': capacity,
  'active': active,
};
