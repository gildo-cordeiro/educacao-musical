/// Monday first, as the school's week starts; 0 (Sunday) goes last.
const weekdaysInOrder = [1, 2, 3, 4, 5, 6, 0];

int compareSlots(Map<String, dynamic> a, Map<String, dynamic> b) {
  final byDay = weekdaysInOrder.indexOf(a['weekday']).compareTo(weekdaysInOrder.indexOf(b['weekday']));
  return byDay != 0 ? byDay : (a['start_time'] as String).compareTo(b['start_time'] as String);
}

/// Active enrollments in a slot loaded with `enrollment_slots(enrollment_id, enrollment:enrollments(status, ...))`
/// (`teacher_enrollments` for teachers).
List<Map<String, dynamic>> activeEnrollments(Map<String, dynamic> slot) => [
  for (final link in (slot['enrollment_slots'] as List?) ?? const [])
    if (link['enrollment']?['status'] == 'active') {...link['enrollment'], 'id': link['enrollment_id']},
];

/// Spots taken by other enrollments: editing an enrollment must not count its own spot against it.
int takenSpots(Map<String, dynamic> slot, {int? exceptEnrollmentId}) =>
    activeEnrollments(slot).where((e) => e['id'] != exceptEnrollmentId).length;

bool hasFreeSpot(Map<String, dynamic> slot, {int? exceptEnrollmentId}) =>
    takenSpots(slot, exceptEnrollmentId: exceptEnrollmentId) < (slot['capacity'] as int);
