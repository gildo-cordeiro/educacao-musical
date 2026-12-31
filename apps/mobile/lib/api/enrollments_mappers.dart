Map<String, dynamic> enrollmentFromApi(Map<String, dynamic> enrollment) => {
  'id': enrollment['id'],
  'student_id': enrollment['studentId'],
  'instrument_id': enrollment['instrumentId'],
  'teacher_id': enrollment['teacherId'],
  'plan_id': enrollment['planId'],
  'status': enrollment['status'],
  'start_date': enrollment['startDate'],
  'monthly_fee': enrollment['monthlyFee'],
  'due_day': enrollment['dueDay'],
  'student': {'name': enrollment['studentName']},
  'instrument': {'name': enrollment['instrumentName']},
  'teacher': {'name': enrollment['teacherName']},
  'plan': {'name': enrollment['planName']},
  'enrollment_slots': [
    for (final slot in enrollment['slots'] as List)
      {
        'slot_id': (slot as Map<String, dynamic>)['id'],
        'slot': {
          'weekday': slot['weekday'],
          'start_time': slot['startTime'],
          'duration_min': slot['durationMin'],
        },
      },
  ],
};
