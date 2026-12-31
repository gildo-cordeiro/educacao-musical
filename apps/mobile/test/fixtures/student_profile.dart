import 'package:escola_musica/screens/student_profile_screen.dart';

import 'invoices.dart';

Map<String, dynamic> enrollment(String instrument, String status, {String start = '2026-03-01'}) => {
  'status': status,
  'start_date': start,
  'monthly_fee': 120,
  'due_day': 10,
  'instrument': {'name': instrument},
  'plan': {'name': 'Comfort'},
  'teacher': {'name': 'Ana'},
  'enrollment_slots': [
    {'slot': {'weekday': 3, 'start_time': '14:00:00'}},
    {'slot': {'weekday': 1, 'start_time': '14:30:00'}},
  ],
};

Map<String, dynamic> attendance(String date, String? status, {String? report, int? makeupFor}) => {
  'status': status,
  'note': null,
  'lesson': {
    'date': date,
    'report': report,
    'makeup': makeupFor != null,
    'teacher': {'name': 'Ana'},
  },
};

/// What the owner loads; [StudentProfile.invoices] is left out for a teacher.
StudentProfile studentProfile({bool withInvoices = true}) => StudentProfile(
  student: {
    'id': 1,
    'name': 'Bia Souza',
    'birth_date': '2014-05-20',
    'phone': null,
    'instagram': 'bia.music',
    'special_needs': 'TDAH: prefere aulas curtas',
    'active': true,
    'guardian': {'name': 'Carla Souza', 'phone': '84 99999-0000', 'cpf': '123.456.789-00'},
  },
  enrollments: [enrollment('Violão', 'ended', start: '2025-02-01'), enrollment('Teclado', 'active')],
  attendance: [
    attendance('2026-11-02', 'present'),
    attendance('2026-11-09', 'absent_makeup'),
    attendance('2026-11-11', 'present', makeupFor: 2),
    attendance('2026-11-16', 'present', report: 'Escala de dó maior'),
  ],
  invoices: withInvoices
      ? [invoice('Bia Souza', 'overdue', amount: 120), invoice('Bia Souza', 'paid', amount: 120)]
      : null,
);
