Map<String, dynamic> studentFromApi(Map<String, dynamic> student) {
  final guardian = student['guardian'] as Map<String, dynamic>?;
  return {
    'id': student['id'],
    'name': student['name'],
    'birth_date': student['birthDate'],
    'phone': student['phone'],
    'instagram': student['instagram'],
    'special_needs': student['specialNeeds'],
    'active': student['active'],
    'guardian': guardian == null
        ? null
        : {'id': guardian['id'], 'name': guardian['name'], 'phone': guardian['phone'], 'cpf': guardian['cpf']},
  };
}

Map<String, dynamic> studentEnrollmentFromApi(Map<String, dynamic> enrollment) => {
  'id': enrollment['id'],
  'student_id': enrollment['studentId'],
  'status': enrollment['status'],
  'start_date': enrollment['startDate'],
  'monthly_fee': enrollment['monthlyFee'],
  'due_day': enrollment['dueDay'],
  'instrument': {'name': enrollment['instrumentName']},
  'plan': {'name': enrollment['planName']},
  'teacher': {'name': enrollment['teacherName']},
  'enrollment_slots': [
    for (final slot in enrollment['slots'] as List)
      {
        'slot': {'weekday': (slot as Map<String, dynamic>)['weekday'], 'start_time': slot['startTime']},
      },
  ],
};

Map<String, dynamic> studentAttendanceFromApi(Map<String, dynamic> lesson) => {
  'status': lesson['attendance'],
  'note': lesson['note'],
  'lesson': {
    'date': lesson['date'],
    'report': lesson['report'],
    'makeup': lesson['makeup'] == true,
    'teacher': {'name': lesson['teacherName']},
  },
};
