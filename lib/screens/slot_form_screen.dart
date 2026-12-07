import 'package:material_ui/material_ui.dart';

import '../domain/slots.dart';
import '../formatters.dart';
import '../main.dart';
import '../utils.dart';
import 'delete_button.dart';

typedef SlotFormOptions = List<List<Map<String, dynamic>>>;

const slotSelect =
    '*, teacher:teachers(name), room:rooms(name), '
    'enrollment_slots(enrollment_id, enrollment:enrollments(status, student:students(name), instrument:instruments(name)))';

/// [slotSelect] for teachers, who read enrollments only through `teacher_enrollments` (ADR 0024).
const teacherSlotSelect =
    '*, teacher:teachers(name), room:rooms(name), '
    'enrollment_slots(enrollment_id, enrollment:teacher_enrollments(status, student:students(name), instrument:instruments(name)))';

/// Pops with the saved slot (as [slotSelect] returns it), or null when nothing was saved.
class SlotFormScreen extends StatefulWidget {
  const SlotFormScreen({
    super.key,
    this.slot,
    this.teacherId,
    this.initialTeacherId,
    this.initialRoomId,
    this.initialWeekday,
    this.initialStartTime,
    this.loadOptions,
  });
  final Map<String, dynamic>? slot;

  /// Teacher of a new slot created from the enrollment form; it can't be changed there.
  final int? teacherId;

  /// Starting values for a new slot, e.g. from a free cell of the agenda; all can be changed.
  final int? initialTeacherId;
  final int? initialRoomId;
  final int? initialWeekday;
  final String? initialStartTime;

  /// Teachers and rooms, in that order. Tests pass fakes here.
  final Future<SlotFormOptions> Function()? loadOptions;

  @override
  State<SlotFormScreen> createState() => _SlotFormScreenState();
}

class _SlotFormScreenState extends State<SlotFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Future<SlotFormOptions> _options;
  late int? _teacherId = widget.slot?['teacher_id'] ?? widget.teacherId ?? widget.initialTeacherId;
  late int? _roomId = widget.slot?['room_id'] ?? widget.initialRoomId;
  late int? _weekday = widget.slot?['weekday'] ?? widget.initialWeekday;
  late String? _startTime = widget.slot == null ? widget.initialStartTime : formatDbTime(widget.slot!['start_time']);
  late String _kind = widget.slot?['kind'] ?? 'individual';
  late final _capacity = TextEditingController(
    text: widget.slot?['kind'] == 'group' ? '${widget.slot!['capacity']}' : '4',
  );
  late bool _active = widget.slot?['active'] ?? true;
  bool _saving = false;

  bool get _isEditing => widget.slot != null;

  @override
  void initState() {
    super.initState();
    _options = _loadOptions();
  }

  Future<SlotFormOptions> _loadOptions() => widget.loadOptions?.call() ?? _loadFromDatabase();

  Future<SlotFormOptions> _loadFromDatabase() {
    final currentTeacher = _teacherId;
    return Future.wait([
      supabase
          .from('teachers')
          .select('id, name')
          .or(currentTeacher == null ? 'active.eq.true' : 'active.eq.true,id.eq.$currentTeacher')
          .order('name'),
      supabase.from('rooms').select().order('name'),
    ]);
  }

  @override
  void dispose() {
    _capacity.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final row = {
      'teacher_id': _teacherId,
      'room_id': _roomId,
      'weekday': _weekday,
      'start_time': _startTime,
      'kind': _kind,
      'capacity': _kind == 'group' ? int.parse(_capacity.text.trim()) : 1,
      'active': _active,
    };
    try {
      final saved = _isEditing
          ? await supabase.from('slots').update(row).eq('id', widget.slot!['id']).select(slotSelect).single()
          : await supabase.from('slots').insert(row).select(slotSelect).single();
      if (mounted) Navigator.of(context).pop(saved);
    } catch (e) {
      if (mounted) showError(context, e, onRetry: _save);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickStartTime() async {
    final current = _startTime?.split(':').map(int.parse).toList();
    final picked = await showTimePicker(
      context: context,
      initialTime: current == null ? const TimeOfDay(hour: 14, minute: 0) : TimeOfDay(hour: current[0], minute: current[1]),
      builder: (context, child) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    if (picked == null || !mounted) return;
    setState(() => _startTime = formatHourMinute(picked.hour, picked.minute));
  }

  String? _required(Object? value) => value == null ? 'Obrigatório' : null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Editar horário' : 'Novo horário'),
        actions: [
          if (_isEditing)
            DeleteButton(
              what: 'este horário',
              delete: deleteRow('slots', widget.slot!['id']),
              inUseMessage: 'Este horário já tem aulas registradas e não pode ser excluído. Desligue "Horário ativo".',
              result: const <String, dynamic>{},
            ),
        ],
      ),
      body: FutureBuilder<SlotFormOptions>(
        future: _options,
        builder: (context, snap) {
          if (snap.hasError) {
            return LoadError(error: snap.error, onRetry: () => setState(() => _options = _loadOptions()));
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final [teachers, rooms] = snap.data!;

          return Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                DropdownButtonFormField<int>(
                  initialValue: _teacherId,
                  decoration: const InputDecoration(labelText: 'Professor *'),
                  items: [for (final t in teachers) DropdownMenuItem(value: t['id'], child: Text(t['name']))],
                  onChanged: widget.teacherId != null ? null : (v) => setState(() => _teacherId = v),
                  validator: _required,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _roomId,
                  decoration: const InputDecoration(labelText: 'Sala *'),
                  items: [for (final r in rooms) DropdownMenuItem(value: r['id'], child: Text(r['name']))],
                  onChanged: (v) => setState(() => _roomId = v),
                  validator: _required,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _weekday,
                  decoration: const InputDecoration(labelText: 'Dia da semana *'),
                  items: [for (final d in weekdaysInOrder) DropdownMenuItem(value: d, child: Text(weekdayName(d)))],
                  onChanged: (v) => setState(() => _weekday = v),
                  validator: _required,
                ),
                const SizedBox(height: 12),
                FormField<String>(
                  validator: (_) => _required(_startTime),
                  builder: (field) => InkWell(
                    onTap: _pickStartTime,
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Início *',
                        helperText: 'A aula dura 1 hora',
                        errorText: field.errorText,
                        suffixIcon: const Icon(Icons.access_time),
                      ),
                      isEmpty: _startTime == null,
                      child: Text(_startTime ?? ''),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'individual', label: Text('Individual'), icon: Icon(Icons.person)),
                    ButtonSegment(value: 'group', label: Text('Grupo'), icon: Icon(Icons.groups)),
                  ],
                  selected: {_kind},
                  onSelectionChanged: (v) => setState(() => _kind = v.first),
                ),
                if (_kind == 'group') ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _capacity,
                    decoration: const InputDecoration(
                      labelText: 'Vagas *',
                      helperText: 'Quantos alunos cabem na turma',
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: digitsOnlyFormatters,
                    validator: (v) {
                      final n = int.tryParse((v ?? '').trim());
                      if (n == null || n < 2) return 'Uma turma tem pelo menos 2 vagas';
                      return n > 50 ? 'No máximo 50 vagas' : null;
                    },
                  ),
                ],
                if (_isEditing)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Horário ativo'),
                    subtitle: const Text('Desligue quando o horário deixar de existir'),
                    value: _active,
                    onChanged: (v) => setState(() => _active = v),
                  ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.save),
                  label: Text(_saving ? 'Salvando…' : 'Salvar'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
