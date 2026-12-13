import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/age.dart';
import '../domain/invoices.dart';
import '../domain/student_profile.dart';
import '../formatters.dart';
import '../main.dart';
import '../utils.dart';
import 'student_form_screen.dart';
import 'delete_button.dart';

// Teachers read the views without fees and the guardian's CPF (ADR 0024).
const _ownerStudentSelect = '*, guardian:guardians(*)';
const _teacherStudentSelect =
    'id, name, birth_date, phone, instagram, special_needs, active, '
    'guardian:teacher_guardians(name, phone)';
const _ownerEnrollmentFields = '*';
const _teacherEnrollmentFields = 'status, start_date';
const _enrollmentEmbeds =
    ', instrument:instruments(name), teacher:teachers(name), plan:plans(name), '
    'enrollment_slots(slot:slots(weekday, start_time))';
const _attendanceSelect = 'status, note, lesson:lessons!inner(date, report, makeup_for_id, teacher:teachers(name))';
const _invoiceSelect = '*, enrollment:enrollments!inner(student_id, instrument:instruments(name))';

/// Everything about one student. RLS and the teacher views decide which rows a teacher sees; [isOwner] picks the columns and sections.
class StudentProfileScreen extends StatefulWidget {
  const StudentProfileScreen({super.key, required this.studentId, required this.isOwner});
  final int studentId;
  final bool isOwner;

  @override
  State<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends State<StudentProfileScreen> {
  late Future<StudentProfile> _profile;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() => _profile = _load());
  }

  Future<StudentProfile> _load() async {
    final id = widget.studentId;
    final owner = widget.isOwner;
    final Future<List<Map<String, dynamic>>?> invoices = owner
        ? supabase
              .from('invoices_with_status')
              .select(_invoiceSelect)
              .eq('enrollment.student_id', id)
              .order('reference_month', ascending: false)
        : Future.value(null);
    final (student, enrollments, attendance, invoiceRows) = await (
      supabase.from('students').select(owner ? _ownerStudentSelect : _teacherStudentSelect).eq('id', id).single(),
      supabase
          .from(owner ? 'enrollments' : 'teacher_enrollments')
          .select((owner ? _ownerEnrollmentFields : _teacherEnrollmentFields) + _enrollmentEmbeds)
          .eq('student_id', id),
      // A null status is a lesson the teacher hasn't marked yet.
      supabase.from('attendance').select(_attendanceSelect).eq('student_id', id).not('status', 'is', null),
      invoices,
    ).wait;
    return StudentProfile(student: student, enrollments: enrollments, attendance: attendance, invoices: invoiceRows);
  }

  Future<void> _edit(Map<String, dynamic> student) async {
    final saved = await Navigator.of(context)
        .push<int>(MaterialPageRoute(builder: (_) => StudentFormScreen(student: student)));
    if (saved != null && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<StudentProfile>(
      future: _profile,
      builder: (context, snap) {
        final profile = snap.connectionState == ConnectionState.done ? snap.data : null;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Ficha do aluno'),
            actions: [
              if (widget.isOwner && profile != null)
                IconButton(
                  tooltip: 'Editar aluno',
                  icon: const Icon(Icons.edit),
                  onPressed: () => _edit(profile.student),
                ),
              if (widget.isOwner && profile != null)
                DeleteButton(
                  what: 'o aluno ${profile.student['name']}',
                  delete: deleteRow('students', widget.studentId),
                  inUseMessage: 'Este aluno está ligado a outros dados e não pode ser excluído. Marque como inativo.',
                ),
            ],
          ),
          body: switch (snap) {
            _ when snap.connectionState != ConnectionState.done => const Center(child: CircularProgressIndicator()),
            _ when snap.hasError => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(loadErrorMessage, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  OutlinedButton(onPressed: _reload, child: const Text('Tentar de novo')),
                ],
              ),
            ),
            _ => RefreshIndicator(
              onRefresh: () async => _reload(),
              child: StudentProfileView(profile: profile!, isOwner: widget.isOwner),
            ),
          },
        );
      },
    );
  }
}

class StudentProfile {
  const StudentProfile({required this.student, required this.enrollments, required this.attendance, this.invoices});

  /// A `students` row with its guardian (`guardians` for the owner, `teacher_guardians` for teachers).
  final Map<String, dynamic> student;
  final List<Map<String, dynamic>> enrollments;
  final List<Map<String, dynamic>> attendance;

  /// Rows of `invoices_with_status`; null for teachers, who can't read them.
  final List<Map<String, dynamic>>? invoices;
}

class StudentProfileView extends StatelessWidget {
  const StudentProfileView({super.key, required this.profile, required this.isOwner});
  final StudentProfile profile;
  final bool isOwner;

  @override
  Widget build(BuildContext context) {
    final student = profile.student;
    final guardian = student['guardian'] as Map<String, dynamic>?;
    final specialNeeds = (student['special_needs'] as String?)?.trim() ?? '';
    final invoices = profile.invoices;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      children: [
        _Header(student: student),
        const SizedBox(height: 16),
        const _SectionTitle('Contato'),
        _ContactCard(student: student),
        if (guardian != null) ...[
          const SizedBox(height: 16),
          const _SectionTitle('Responsável'),
          _GuardianCard(guardian: guardian, showCpf: isOwner),
        ],
        if (specialNeeds.isNotEmpty) ...[
          const SizedBox(height: 16),
          const _SectionTitle('Necessidades específicas'),
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.health_and_safety),
              title: Text(specialNeeds),
              subtitle: const Text('Visível só para o administrador e os professores do aluno'),
            ),
          ),
        ],
        const SizedBox(height: 16),
        const _SectionTitle('Matrículas'),
        _EnrollmentList(enrollments: sortEnrollments(profile.enrollments), showFee: isOwner),
        const SizedBox(height: 16),
        const _SectionTitle('Presença e relatórios'),
        _AttendanceList(attendance: sortAttendance(profile.attendance)),
        if (invoices != null) ...[
          const SizedBox(height: 16),
          const _SectionTitle('Mensalidades'),
          _InvoiceList(invoices: invoices),
        ],
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
  );
}

/// Cards of list rows, 8 apart, or one card with [empty] when there are none.
class _Rows extends StatelessWidget {
  const _Rows({required this.children, required this.empty});
  final List<Widget> children;
  final String empty;

  @override
  Widget build(BuildContext context) {
    final rows = children.isEmpty ? [ListTile(title: Text(empty))] : children;
    return Column(
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0) const SizedBox(height: 8),
          Card(margin: EdgeInsets.zero, clipBehavior: Clip.antiAlias, child: row),
        ],
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.student});
  final Map<String, dynamic> student;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = student['name'] as String;
    final birth = student['birth_date'] as String?;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(radius: 28, child: Text(name[0].toUpperCase(), style: theme.textTheme.titleLarge)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
                  if (birth != null)
                    Text(
                      '${ageFrom(DateTime.parse(birth))} anos · nasceu em ${shortDateFormat.format(DateTime.parse(birth))}',
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                ],
              ),
            ),
            if (student['active'] != true) const Chip(label: Text('Inativo')),
          ],
        ),
      ),
    );
  }
}

Future<void> _openWhatsApp(BuildContext context, String? phone) async {
  final uri = whatsAppUri(phone, '');
  if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Não foi possível abrir o WhatsApp. Confira o telefone.')));
    }
  }
}

Widget _phoneTile(BuildContext context, String label, String? phone) => ListTile(
  leading: const Icon(Icons.phone),
  title: Text(phone == null ? 'Sem telefone' : formatStoredPhone(phone)),
  subtitle: Text(label),
  trailing: phone == null
      ? null
      : IconButton(
          tooltip: 'Abrir no WhatsApp',
          icon: const Icon(Icons.chat),
          onPressed: () => _openWhatsApp(context, phone),
        ),
);

class _ContactCard extends StatelessWidget {
  const _ContactCard({required this.student});
  final Map<String, dynamic> student;

  @override
  Widget build(BuildContext context) {
    final instagram = student['instagram'] as String?;
    return _Rows(
      empty: '',
      children: [
        _phoneTile(context, 'Telefone do aluno', student['phone']),
        if (instagram != null)
          ListTile(
            leading: const Icon(Icons.alternate_email),
            title: Text('@$instagram'),
            subtitle: const Text('Instagram'),
          ),
      ],
    );
  }
}

class _GuardianCard extends StatelessWidget {
  const _GuardianCard({required this.guardian, required this.showCpf});
  final Map<String, dynamic> guardian;
  final bool showCpf;

  @override
  Widget build(BuildContext context) {
    final cpf = guardian['cpf'] as String?;
    return _Rows(
      empty: '',
      children: [
        ListTile(leading: const Icon(Icons.person), title: Text(guardian['name']), subtitle: const Text('Nome')),
        _phoneTile(context, 'Telefone do responsável', guardian['phone']),
        if (showCpf && cpf != null)
          ListTile(leading: const Icon(Icons.badge), title: Text(cpf), subtitle: const Text('CPF')),
      ],
    );
  }
}

class _EnrollmentList extends StatelessWidget {
  const _EnrollmentList({required this.enrollments, required this.showFee});
  final List<Map<String, dynamic>> enrollments;
  final bool showFee;

  @override
  Widget build(BuildContext context) {
    return _Rows(
      empty: 'Nenhuma matrícula.',
      children: [
        for (final e in enrollments)
          ListTile(
            leading: const Icon(Icons.music_note),
            title: Text('${e['instrument']['name']} · ${e['plan']['name']}'),
            subtitle: Text(
              [
                'Com ${e['teacher']?['name'] ?? 'outro professor'} desde '
                    '${shortDateFormat.format(DateTime.parse(e['start_date']))}',
                if (showFee) '${formatCurrency(e['monthly_fee'])} · vence dia ${e['due_day']}',
                switch (enrollmentSlots(e)) {
                  [] => 'Sem horário',
                  final slots => slots.map(formatSlotTime).join(', '),
                },
              ].join('\n'),
            ),
            isThreeLine: true,
            trailing: e['status'] == 'active' ? null : const Chip(label: Text('Encerrada')),
          ),
      ],
    );
  }
}

class _AttendanceList extends StatelessWidget {
  const _AttendanceList({required this.attendance});
  final List<Map<String, dynamic>> attendance;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = attendanceSummary(attendance);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (attendance.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Text(
              '${summary.present} presença(s) · ${summary.absent} falta(s)',
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        _Rows(
          empty: 'Nenhuma aula registrada.',
          children: [
            for (final a in attendance)
              ListTile(
                leading: Icon(
                  a['status'] == 'present' ? Icons.check_circle : Icons.cancel,
                  color: a['status'] == 'present' ? theme.colorScheme.primary : theme.colorScheme.error,
                ),
                title: Text(
                  '${shortDateFormat.format(DateTime.parse(a['lesson']['date']))} · '
                  '${attendanceLabels[a['status']]}',
                ),
                subtitle: _lessonText(a) == null ? null : Text(_lessonText(a)!),
              ),
          ],
        ),
      ],
    );
  }

  String? _lessonText(Map<String, dynamic> a) {
    final teacher = a['lesson']['teacher']?['name'] as String?;
    final parts = [
      if (teacher != null) a['lesson']['makeup_for_id'] == null ? 'Com $teacher' : 'Reposição com $teacher',
      for (final text in [a['lesson']['report'], a['note']])
        if (text is String && text.trim().isNotEmpty) text.trim(),
    ];
    return parts.isEmpty ? null : parts.join('\n');
  }
}

class _InvoiceList extends StatelessWidget {
  const _InvoiceList({required this.invoices});
  final List<Map<String, dynamic>> invoices;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final overdue = overdueInvoices(invoices);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(
            overdue.count == 0
                ? 'Nenhuma mensalidade atrasada.'
                : '${overdue.count} atrasada(s), total de ${formatCurrency(overdue.total)}',
            style: TextStyle(
              color: overdue.count == 0 ? scheme.onSurfaceVariant : scheme.error,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        _Rows(
          empty: 'Nenhuma mensalidade.',
          children: [
            for (final i in invoices)
              ListTile(
                title: Text('${formatMonth(DateTime.parse(i['reference_month']))} · ${instrumentName(i)}'),
                subtitle: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text:
                            'Vence ${shortDateFormat.format(DateTime.parse(i['due_date']))} · '
                            '${formatCurrency(i['amount'])}\n',
                      ),
                      TextSpan(
                        text: invoiceStatusLabels[i['computed_status']],
                        style: TextStyle(
                          color: switch (i['computed_status']) {
                            'overdue' => scheme.error,
                            'due_soon' => scheme.primary,
                            _ => scheme.onSurfaceVariant,
                          },
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                isThreeLine: true,
              ),
          ],
        ),
      ],
    );
  }
}
