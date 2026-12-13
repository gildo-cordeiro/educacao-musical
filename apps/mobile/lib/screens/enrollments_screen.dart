import 'package:material_ui/material_ui.dart';

import '../domain/slots.dart';
import '../formatters.dart';
import '../main.dart';
import '../utils.dart';
import 'enrollment_form_screen.dart';

const _enrollmentSelect = '*, student:students(name), instrument:instruments(name), '
    'teacher:teachers(name), plan:plans(name), enrollment_slots(slot_id, slot:slots(weekday, start_time))';

class EnrollmentsScreen extends StatefulWidget {
  const EnrollmentsScreen({super.key});

  @override
  State<EnrollmentsScreen> createState() => _EnrollmentsScreenState();
}

class _EnrollmentsScreenState extends State<EnrollmentsScreen> {
  late Future<List<Map<String, dynamic>>> _enrollments;
  bool _showEnded = false;
  int? _teacherFilter;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _enrollments = supabase.from('enrollments').select(_enrollmentSelect).order('id', ascending: false);
    });
  }

  Future<void> _openForm([Map<String, dynamic>? enrollment]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => EnrollmentFormScreen(enrollment: enrollment)),
    );
    if (saved == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Matrículas')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Nova matrícula'),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _enrollments,
        builder: (context, snap) {
          if (snap.hasError) return LoadError(error: snap.error, onRetry: _reload);
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());

          final all = snap.data!;
          final teachers = {for (final e in all) e['teacher_id'] as int: e['teacher']['name'] as String}
              .entries
              .toList()
            ..sort((a, b) => a.value.compareTo(b.value));
          // After a save, the filtered teacher may no longer have any enrollment.
          final teacherFilter = teachers.any((t) => t.key == _teacherFilter) ? _teacherFilter : null;
          final list = all
              .where((e) => _showEnded || e['status'] == 'active')
              .where((e) => teacherFilter == null || e['teacher_id'] == teacherFilter)
              .toList();

          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                FilterChip(
                  label: const Text('Mostrar encerradas'),
                  selected: _showEnded,
                  onSelected: (v) => setState(() => _showEnded = v),
                ),
                DropdownButton<int?>(
                  value: teacherFilter,
                  hint: const Text('Todos os professores'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Todos os professores')),
                    for (final t in teachers)
                      DropdownMenuItem(
                        value: t.key,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 200),
                          child: Text(t.value, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => _teacherFilter = v),
                ),
              ]),
            ),
            Expanded(
              child: list.isEmpty
                  ? const Center(child: Text('Nenhuma matrícula.'))
                  : ListView.separated(
                      itemCount: list.length,
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        final e = list[i];
                        return Card(
                          margin: EdgeInsets.zero,
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            title: Text('${e['student']['name']} · ${e['instrument']['name']}'),
                            subtitle: Text('${e['plan']['name']} com ${e['teacher']['name']} · '
                                '${formatCurrency(e['monthly_fee'])} · vence dia ${e['due_day']}'
                                '${_slotsText(e)}'),
                            trailing: e['status'] == 'active'
                                ? const Icon(Icons.chevron_right)
                                : const Chip(label: Text('Encerrada')),
                            onTap: () => _openForm(e),
                          ),
                        );
                      },
                    ),
            ),
          ]);
        },
      ),
    );
  }
}

String _slotsText(Map<String, dynamic> enrollment) {
  final slots = [for (final link in enrollment['enrollment_slots'] as List) link['slot'] as Map<String, dynamic>]
    ..sort(compareSlots);
  return slots.isEmpty ? '\nSem horário' : '\n${slots.map(formatSlotTime).join(', ')}';
}
