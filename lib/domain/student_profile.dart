import 'slots.dart';

/// Labels for `attendance.status`.
const attendanceLabels = {
  'present': 'Presente',
  'absent': 'Faltou',
  'absent_makeup': 'Faltou, com reposição',
};

/// Active enrollments first, then ended ones; newest start date first within each group.
List<Map<String, dynamic>> sortEnrollments(List<Map<String, dynamic>> enrollments) {
  int rank(Map<String, dynamic> e) => e['status'] == 'active' ? 0 : 1;
  return [...enrollments]..sort((a, b) {
      final byRank = rank(a).compareTo(rank(b));
      return byRank != 0 ? byRank : (b['start_date'] as String).compareTo(a['start_date'] as String);
    });
}

/// The enrollment's weekly slots, loaded with `enrollment_slots(slot:slots(weekday, start_time))`, in week order.
List<Map<String, dynamic>> enrollmentSlots(Map<String, dynamic> enrollment) =>
    [for (final link in (enrollment['enrollment_slots'] as List?) ?? const []) link['slot'] as Map<String, dynamic>]
      ..sort(compareSlots);

/// Attendance rows, loaded with `lesson:lessons(date, ...)`, newest lesson first.
List<Map<String, dynamic>> sortAttendance(List<Map<String, dynamic>> attendance) =>
    [...attendance]..sort((a, b) => (b['lesson']['date'] as String).compareTo(a['lesson']['date'] as String));

class AttendanceSummary {
  const AttendanceSummary({required this.present, required this.absent});
  final int present;
  final int absent;
}

AttendanceSummary attendanceSummary(List<Map<String, dynamic>> attendance) {
  int count(bool Function(String?) test) => attendance.where((a) => test(a['status'])).length;
  return AttendanceSummary(present: count((s) => s == 'present'), absent: count((s) => s?.startsWith('absent') ?? false));
}

/// What the student owes now: invoices of `invoices_with_status` whose `computed_status` is overdue.
({int count, num total}) overdueInvoices(List<Map<String, dynamic>> invoices) {
  final overdue = invoices.where((i) => i['computed_status'] == 'overdue');
  return (count: overdue.length, total: overdue.fold<num>(0, (sum, i) => sum + (i['amount'] as num)));
}
