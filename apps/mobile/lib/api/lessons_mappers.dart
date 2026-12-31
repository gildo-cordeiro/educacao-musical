Map<String, dynamic> lessonFromApi(Map<String, dynamic> lesson) => {
  'id': lesson['id'],
  'date': lesson['date'],
  'start_time': lesson['startTime'],
  'duration_min': lesson['durationMin'],
  'status': lesson['status'],
  'report': lesson['report'],
  'room_id': lesson['roomId'],
  'room': {'name': lesson['roomName']},
  'teacher_id': lesson['teacherId'],
  'teacher': {'name': lesson['teacherName']},
  'makeup_for': lesson['makeupForDate'] == null ? null : {'date': lesson['makeupForDate']},
  'moved_from_date': lesson['movedFromDate'],
  'moved_to_date': lesson['movedToDate'],
  'attendance': [
    for (final a in lesson['attendance'] as List)
      {
        'student_id': (a as Map<String, dynamic>)['studentId'],
        'status': a['status'],
        'note': a['note'],
        'student': {'name': a['studentName']},
        'makeup': a['makeup'] == null ? null : makeupRefFromApi(a['makeup'] as Map<String, dynamic>),
      },
  ],
};

Map<String, dynamic> makeupRefFromApi(Map<String, dynamic> makeup) => {
  'lesson_id': makeup['lessonId'],
  'date': makeup['date'],
  'start_time': makeup['startTime'],
  'room_id': makeup['roomId'],
};

Map<String, dynamic> holidayFromApi(Map<String, dynamic> holiday) => {'date': holiday['date'], 'name': holiday['name']};
