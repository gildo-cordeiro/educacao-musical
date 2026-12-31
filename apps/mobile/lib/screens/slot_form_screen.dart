import 'package:material_ui/material_ui.dart';

import '../api/catalog_api.dart';
import '../api/schedule_api.dart';
import '../api/teachers_api.dart';
import '../domain/options.dart';
import '../domain/slots.dart';
import '../formatters.dart';
import '../utils.dart';
import 'delete_button.dart';

const slotDurations = [30, 45, 60, 90, 120];

typedef SlotFormOptions = List<List<Map<String, dynamic>>>;

/// Pops with the saved slot (as `loadSlots` returns it), or null when nothing was saved.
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
  late Future<SlotFormOptions> _options;
  late int? _teacherId = widget.slot?['teacher_id'] ?? widget.teacherId ?? widget.initialTeacherId;
  late int? _roomId = widget.slot?['room_id'] ?? widget.initialRoomId;
  late int? _weekday = widget.slot?['weekday'] ?? widget.initialWeekday;
  late String? _startTime = widget.slot == null ? widget.initialStartTime : formatDbTime(widget.slot!['start_time']);
  late String _kind = widget.slot?['kind'] ?? 'individual';
  late final _capacity = TextEditingController(
    text: widget.slot?['kind'] == 'group' ? '${widget.slot!['capacity']}' : '4',
  );
  late int _durationMin = widget.slot?['duration_min'] ?? 60;
  late bool _active = widget.slot?['active'] ?? true;
  bool _saving = false;
  int? _savedId;

  bool get _isEditing => widget.slot != null;

  List<Map<String, dynamic>> get _students => widget.slot == null ? const [] : activeEnrollments(widget.slot!);

  List<int> get _durations => {...slotDurations, _durationMin}.toList()..sort();

  @override
  void initState() {
    super.initState();
    _options = _loadOptions();
  }

  Future<SlotFormOptions> _loadOptions() => widget.loadOptions?.call() ?? _loadFromApi();

  Future<SlotFormOptions> _loadFromApi() async {
    final currentTeacher = _teacherId;
    final [teachers, rooms] = await Future.wait([loadTeachers(), loadRooms()]);
    return [
      activeOrCurrent(teachers, currentIds: [currentTeacher]),
      rooms,
    ];
  }

  @override
  void dispose() {
    _capacity.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final id = await saveSlot(
        widget.slot?['id'] ?? _savedId,
        teacherId: _teacherId!,
        roomId: _roomId!,
        weekday: _weekday!,
        startTime: _startTime!,
        durationMin: _durationMin,
        kind: _kind,
        capacity: _kind == 'group' ? int.parse(_capacity.text.trim()) : 1,
        active: _active,
      );
      _savedId = id;
      final saved = (await loadSlots()).firstWhere((s) => s['id'] == id);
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
      initialTime: current == null
          ? const TimeOfDay(hour: 14, minute: 0)
          : TimeOfDay(hour: current[0], minute: current[1]),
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
              delete: () => deleteSlot(widget.slot!['id']),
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
                if (_students.isNotEmpty) ...[
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.lock_outline),
                      title: Text('Alunos neste horário: ${_students.map((e) => e['student']['name']).join(', ')}'),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                DropdownButtonFormField<int>(
                  initialValue: _teacherId,
                  decoration: InputDecoration(
                    labelText: 'Professor *',
                    helperText: _students.isNotEmpty ? 'Tire o aluno nas matrículas para trocar o professor.' : null,
                    suffixIcon: _students.isNotEmpty ? const Icon(Icons.lock_outline) : null,
                  ),
                  items: [for (final t in teachers) DropdownMenuItem(value: t['id'], child: Text(t['name']))],
                  onChanged: widget.teacherId != null || _students.isNotEmpty
                      ? null
                      : (v) => setState(() => _teacherId = v),
                  validator: _required,
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: _roomId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Sala *'),
                        items: [for (final r in rooms) DropdownMenuItem(value: r['id'], child: Text(r['name']))],
                        onChanged: (v) => setState(() => _roomId = v),
                        validator: _required,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: _weekday,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Dia *'),
                        items: [
                          for (final d in weekdaysInOrder) DropdownMenuItem(value: d, child: Text(weekdayName(d))),
                        ],
                        onChanged: (v) => setState(() => _weekday = v),
                        validator: _required,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: FormField<String>(
                        validator: (_) => _required(_startTime),
                        builder: (field) => InkWell(
                          onTap: _pickStartTime,
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: 'Início *',
                              errorText: field.errorText,
                              suffixIcon: const Icon(Icons.access_time),
                            ),
                            isEmpty: _startTime == null,
                            child: Text(_startTime ?? ''),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: _durationMin,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Duração'),
                        items: [for (final m in _durations) DropdownMenuItem(value: m, child: Text('$m min'))],
                        onChanged: (v) => setState(() => _durationMin = v ?? _durationMin),
                      ),
                    ),
                  ],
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
                    subtitle: Text(
                      _students.isNotEmpty ? 'Só desativa sem alunos' : 'Desligue quando o horário deixar de existir',
                    ),
                    value: _active,
                    onChanged: _students.isNotEmpty ? null : (v) => setState(() => _active = v),
                  ),
                if (_isEditing)
                  const ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.repeat),
                    title: Text('Vale toda semana, a partir de hoje. Aulas passadas não mudam.'),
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
