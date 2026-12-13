import 'package:escola_musica/domain/student_profile.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/invoices.dart';
import 'fixtures/student_profile.dart';

void main() {
  test('active enrollments come first, newest first within each group', () {
    final sorted = sortEnrollments([
      enrollment('Violão', 'ended', start: '2025-02-01'),
      enrollment('Bateria', 'active', start: '2025-08-01'),
      enrollment('Teclado', 'active', start: '2026-03-01'),
      enrollment('Ukulele', 'ended', start: '2025-09-01'),
    ]);
    expect([for (final e in sorted) e['instrument']['name']], ['Teclado', 'Bateria', 'Ukulele', 'Violão']);
  });

  test('slots of an enrollment come in week order', () {
    final slots = enrollmentSlots(enrollment('Teclado', 'active'));
    expect([for (final s in slots) s['weekday']], [1, 3]);
    expect(enrollmentSlots({'enrollment_slots': []}), isEmpty);
  });

  test('attendance is newest first and summed as presences and absences', () {
    final rows = [
      attendance('2026-11-02', 'present'),
      attendance('2026-11-16', 'absent_makeup'),
      attendance('2026-11-09', 'absent'),
    ];
    expect([for (final a in sortAttendance(rows)) a['lesson']['date']], ['2026-11-16', '2026-11-09', '2026-11-02']);
    final summary = attendanceSummary(rows);
    expect((summary.present, summary.absent), (1, 2));
    final unmarked = attendanceSummary([...rows, attendance('2026-11-23', null)]);
    expect((unmarked.present, unmarked.absent), (1, 2));
  });

  test('overdue invoices are counted and summed', () {
    final overdue = overdueInvoices([
      invoice('Bia', 'overdue', amount: 120),
      invoice('Bia', 'overdue', amount: 80.5),
      invoice('Bia', 'due_soon', amount: 120),
      invoice('Bia', 'paid', amount: 120),
    ]);
    expect(overdue.count, 2);
    expect(overdue.total, 200.5);
  });
}
