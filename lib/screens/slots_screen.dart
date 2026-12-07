import 'package:material_ui/material_ui.dart';

import '../domain/slots.dart';
import '../formatters.dart';
import '../main.dart';
import '../utils.dart';
import 'slot_form_screen.dart';

class SlotsScreen extends StatefulWidget {
  const SlotsScreen({super.key, this.loadSlots});

  /// Tests pass fakes here.
  final Future<List<Map<String, dynamic>>> Function()? loadSlots;

  @override
  State<SlotsScreen> createState() => _SlotsScreenState();
}

class _SlotsScreenState extends State<SlotsScreen> {
  late Future<List<Map<String, dynamic>>> _slots;
  bool _showInactive = false;
  int? _teacherFilter;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _slots = widget.loadSlots?.call() ?? supabase.from('slots').select(slotSelect);
    });
  }

  Future<void> _openForm([Map<String, dynamic>? slot]) async {
    final saved = await Navigator.of(context)
        .push<Map<String, dynamic>>(MaterialPageRoute(builder: (_) => SlotFormScreen(slot: slot)));
    if (saved != null) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Horários')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Novo horário'),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _slots,
        builder: (context, snap) {
          if (snap.hasError) return LoadError(error: snap.error, onRetry: _reload);
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());

          final all = snap.data!;
          final teachers = {
            for (final s in all) s['teacher_id'] as int: s['teacher']['name'] as String,
          }.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
          final teacherFilter = teachers.any((t) => t.key == _teacherFilter) ? _teacherFilter : null;
          final list =
              all
                  .where((s) => _showInactive || s['active'] == true)
                  .where((s) => teacherFilter == null || s['teacher_id'] == teacherFilter)
                  .toList()
                ..sort(compareSlots);

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilterChip(
                      label: const Text('Mostrar desativados'),
                      selected: _showInactive,
                      onSelected: (v) => setState(() => _showInactive = v),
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
                  ],
                ),
              ),
              Expanded(
                child: list.isEmpty
                    ? const Center(child: Text('Nenhum horário.'))
                    : ListView.separated(
                        itemCount: list.length,
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, i) => _SlotTile(slot: list[i], onTap: () => _openForm(list[i])),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SlotTile extends StatelessWidget {
  const _SlotTile({required this.slot, required this.onTap});
  final Map<String, dynamic> slot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final students = activeEnrollments(slot).map((e) => e['student']['name'] as String).toList();
    final capacity = slot['capacity'] as int;
    final kind = slot['kind'] == 'group' ? 'Grupo · ${students.length} de $capacity vagas' : 'Individual';
    final Widget? trailing = slot['active'] != true
        ? const Chip(label: Text('Desativado'))
        : students.length >= capacity
        ? const Chip(label: Text('Cheio'))
        : null;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        title: Text('${formatSlotTime(slot)} · ${slot['room']['name']}'),
        subtitle: Text(
          ['${slot['teacher']['name']} · $kind', if (students.isNotEmpty) students.join(', ') else 'Livre'].join('\n'),
        ),
        isThreeLine: true,
        trailing: trailing,
        onTap: onTap,
      ),
    );
  }
}
