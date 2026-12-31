Map<String, dynamic> leadFromApi(Map<String, dynamic> lead) => {
  'id': lead['id'],
  'name': lead['name'],
  'phone': lead['phone'],
  'instrument_id': lead['instrumentId'],
  'teacher_id': lead['teacherId'],
  'trial_class_at': lead['trialClassAt'],
  'status': lead['status'],
  'student_id': lead['studentId'],
  'instrument': lead['instrumentName'] == null ? null : {'name': lead['instrumentName']},
  'teacher': lead['teacherName'] == null ? null : {'name': lead['teacherName']},
};
