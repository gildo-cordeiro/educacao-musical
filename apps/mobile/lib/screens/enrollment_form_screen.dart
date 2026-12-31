import 'package:material_ui/material_ui.dart';

import '../api/catalog_api.dart';
import '../api/enrollments_api.dart';
import '../api/schedule_api.dart';
import '../api/students_api.dart';
import '../api/teachers_api.dart';
import '../domain/options.dart';
import '../domain/pricing.dart';
import '../domain/slots.dart';
import '../formatters.dart';
import '../utils.dart';
import 'slot_form_screen.dart';
import 'delete_button.dart';

typedef EnrollmentFormOptions = List<List<Map<String, dynamic>>>;

class EnrollmentFormScreen extends StatefulWidget {
  const EnrollmentFormScreen({super.key, this.enrollment, this.prefill, this.loadOptions});
  final Map<String, dynamic>? enrollment;

  /// Student, instrument and teacher to start a new enrollment with (e.g. from a converted lead).
  final Map<String, dynamic>? prefill;

  /// Students, instruments, teachers, plans and slots (as `loadSlots` returns them), in that order.
  /// Tests pass fakes here.
  final Future<EnrollmentFormOptions> Function()? loadOptions;

  @override
  State<EnrollmentFormScreen> createState() => _EnrollmentFormScreenState();
}

class _EnrollmentFormScreenState extends State<EnrollmentFormScreen> {
  final _form = GlobalKey<FormState>();
  late Future<EnrollmentFormOptions> _options;
  late int? _studentId = _initial?['student_id'];
  late int? _instrumentId = _initial?['instrument_id'];
  late int? _teacherId = _initial?['teacher_id'];
  late int? _planId = widget.enrollment?['plan_id'];
  late DateTime _startDate = widget.enrollment == null
      ? DateTime.now()
      : DateTime.parse(widget.enrollment!['start_date']);
  late int _dueDay = widget.enrollment?['due_day'] ?? DateTime.now().day;
  late bool _active = (widget.enrollment?['status'] ?? 'active') == 'active';
  late final _monthlyFee =
      TextEditingController(text: _initialFee());
  late final List<int> _slotIds = [
    for (final link in (widget.enrollment?['enrollment_slots'] as List?) ?? const []) link['slot_id'] as int,
  ];
  final List<Map<String, dynamic>> _createdSlots = [];
  bool _saving = false;

  bool get _isEditing => widget.enrollment != null;
  Map<String, dynamic>? get _initial => widget.enrollment ?? widget.prefill;

  @override
  void initState() {
    super.initState();
    _options = _loadOptions();
  }

  Future<EnrollmentFormOptions> _loadOptions() => widget.loadOptions?.call() ?? _loadFromApi();

  String _initialFee() {
    final fee = widget.enrollment?['monthly_fee'];
    return fee == null ? '' : formatDecimalInput(fee);
  }

  Future<EnrollmentFormOptions> _loadFromApi() async {
    final [students, instruments, teachers, plans, slots] = await Future.wait([
      loadStudents(),
      loadInstruments(),
      loadTeachers(),
      loadPlans(),
      loadSlots(),
    ]);
    return [
      activeOrCurrent(students, currentIds: [_initial?['student_id']]),
      instruments,
      activeOrCurrent(teachers, currentIds: [_initial?['teacher_id']]),
      plans,
      activeOrCurrent(slots, currentIds: _slotIds),
    ];
  }

  @override
  void dispose() {
    _monthlyFee.dispose();
    super.dispose();
  }

  void _suggestMonthlyFee(List<Map<String, dynamic>> instruments, List<Map<String, dynamic>> plans) {
    if (_instrumentId == null || _planId == null) return;
    final instrument = instruments.firstWhere((i) => i['id'] == _instrumentId);
    final plan = plans.firstWhere((p) => p['id'] == _planId);
    _monthlyFee.text = formatDecimalInput(suggestedMonthlyFee(
      priceTier: instrument['price_tier'],
      drumsPrice: plan['drums_price'],
      standardPrice: plan['standard_price'],
    ));
  }

  Widget _feeHint(List<Map<String, dynamic>> instruments, List<Map<String, dynamic>> plans) {
    if (!_isEditing) return const SizedBox.shrink();
    final instrument = instruments.where((i) => i['id'] == _instrumentId).firstOrNull;
    final plan = plans.where((p) => p['id'] == _planId).firstOrNull;
    if (instrument == null || plan == null) return const SizedBox.shrink();
    final planFee = suggestedMonthlyFee(
      priceTier: instrument['price_tier'],
      drumsPrice: plan['drums_price'],
      standardPrice: plan['standard_price'],
    );
    final current = parseDecimal(_monthlyFee.text);
    if (current == null || current == planFee) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hoje o plano ${plan['name']} custa ${formatCurrency(planFee)}. '
                'Esta matrícula está com ${formatCurrency(current)}.',
              ),
              const SizedBox(height: 4),
              const Text('Se o valor foi combinado à parte, é só deixar como está.'),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () => _monthlyFee.text = formatDecimalInput(planFee),
                  child: Text('Usar ${formatCurrency(planFee)}'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _teaches(Map<String, dynamic> teacher, int? instrumentId) =>
      (teacher['teacher_instruments'] as List).any((ti) => ti['instrument_id'] == instrumentId);

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _dueDay = dueDayAfterStartChange(currentDueDay: _dueDay, oldStart: _startDate, newStart: picked);
        _startDate = picked;
      });
    }
  }

  Future<void> _pickSlot(List<Map<String, dynamic>> slots) async {
    final enrollmentId = widget.enrollment?['id'] as int?;
    final free = slots
        .where((s) =>
            s['teacher_id'] == _teacherId &&
            s['active'] == true &&
            !_slotIds.contains(s['id']) &&
            hasFreeSpot(s, exceptEnrollmentId: enrollmentId))
        .toList()
      ..sort(compareSlots);
    final picked = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: free.isEmpty
            ? const Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, 32),
                child: Text('Nenhum horário livre desse professor. Use "Criar horário".'),
              )
            : ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 16), children: [
                for (final s in free)
                  ListTile(
                    title: Text(formatSlotTime(s)),
                    subtitle: Text(_slotDetails(s, enrollmentId)),
                    onTap: () => Navigator.of(context).pop(s['id'] as int),
                  ),
              ]),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _slotIds.add(picked));
  }

  Future<void> _createSlot() async {
    final created = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => SlotFormScreen(teacherId: _teacherId)),
    );
    if (created == null || !mounted) return;
    setState(() {
      _createdSlots.add(created);
      _slotIds.add(created['id']);
    });
  }

  String _slotDetails(Map<String, dynamic> slot, int? enrollmentId) {
    final room = slot['room']?['name'] ?? '';
    if (slot['kind'] != 'group') return '$room · Individual';
    final taken = takenSpots(slot, exceptEnrollmentId: enrollmentId);
    return '$room · Grupo, $taken de ${slot['capacity']} vagas ocupadas';
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await saveEnrollment(
        widget.enrollment?['id'],
        studentId: _studentId!,
        instrumentId: _instrumentId!,
        teacherId: _teacherId!,
        planId: _planId!,
        monthlyFee: parseDecimal(_monthlyFee.text)!,
        startDate: _startDate,
        dueDay: _dueDay,
        active: _active,
        slotIds: _slotIds,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showError(context, e, onRetry: _save);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _required(Object? value) => value == null ? 'Obrigatório' : null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Editar matrícula' : 'Nova matrícula'),
        actions: [
          if (_isEditing)
            DeleteButton(
              what: 'esta matrícula',
              delete: () => deleteEnrollment(widget.enrollment!['id']),
              inUseMessage: 'Esta matrícula está ligada a outros dados e não pode ser excluída. Encerre a matrícula.',
            ),
        ],
      ),
      body: FutureBuilder<EnrollmentFormOptions>(
        future: _options,
        builder: (context, snap) {
          if (snap.hasError) {
            return LoadError(error: snap.error, onRetry: () => setState(() => _options = _loadOptions()));
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final [students, instruments, teachers, plans, loadedSlots] = snap.data!;
          final slots = [...loadedSlots, ..._createdSlots];
          final classesPerWeek = plans.where((p) => p['id'] == _planId).firstOrNull?['classes_per_week'] as int?;
          final teachersForInstrument = _instrumentId == null
              ? teachers
              : teachers.where((t) => _teaches(t, _instrumentId) || t['id'] == _teacherId).toList();

          return Form(
            key: _form,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              DropdownButtonFormField<int>(
                initialValue: _studentId,
                decoration: const InputDecoration(labelText: 'Aluno *'),
                items: [for (final s in students) DropdownMenuItem(value: s['id'], child: Text(s['name']))],
                onChanged: _isEditing ? null : (v) => setState(() => _studentId = v),
                validator: _required,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _instrumentId,
                decoration: const InputDecoration(labelText: 'Instrumento *'),
                items: [for (final i in instruments) DropdownMenuItem(value: i['id'], child: Text(i['name']))],
                onChanged: (v) => setState(() {
                  _instrumentId = v;
                  final current = teachers.where((t) => t['id'] == _teacherId).firstOrNull;
                  if (current != null && !_teaches(current, v)) _teacherId = null;
                  _suggestMonthlyFee(instruments, plans);
                }),
                validator: _required,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                key: ValueKey('teacher-$_instrumentId'),
                initialValue: _teacherId,
                decoration: InputDecoration(
                  labelText: 'Professor *',
                  helperText: teachersForInstrument.isEmpty
                      ? 'Nenhum professor dá esse instrumento. Ajuste em Professores.'
                      : null,
                ),
                items: [
                  for (final t in teachersForInstrument) DropdownMenuItem(value: t['id'], child: Text(t['name'])),
                ],
                onChanged: (v) => setState(() {
                  _teacherId = v;
                  _slotIds.removeWhere((id) => !slots.any((s) => s['id'] == id && s['teacher_id'] == v));
                }),
                validator: _required,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _planId,
                decoration: const InputDecoration(labelText: 'Plano *'),
                items: [
                  for (final p in plans)
                    DropdownMenuItem(
                      value: p['id'],
                      child: Text('${p['name']} (${p['classes_per_week']}x por semana)'),
                    ),
                ],
                onChanged: (v) => setState(() {
                  _planId = v;
                  _suggestMonthlyFee(instruments, plans);
                }),
                validator: _required,
              ),
              const SizedBox(height: 16),
              _SlotsField(
                slots: [for (final id in _slotIds) ...slots.where((s) => s['id'] == id)],
                classesPerWeek: classesPerWeek,
                required: _active,
                canAdd: _teacherId != null,
                details: (s) => _slotDetails(s, widget.enrollment?['id']),
                onRemove: (id) => setState(() => _slotIds.remove(id)),
                onPick: () => _pickSlot(slots),
                onCreate: _createSlot,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _monthlyFee,
                decoration: const InputDecoration(
                  labelText: 'Mensalidade *',
                  prefixText: r'R$ ',
                  helperText: 'Sugerida pelo plano e instrumento; pode ajustar',
                ),
                keyboardType: TextInputType.number,
                inputFormatters: moneyInputFormatters,
                validator: (v) {
                  final fee = parseDecimal(v);
                  return (fee == null || fee <= 0) ? 'Informe um valor maior que zero' : null;
                },
              ),
              ListenableBuilder(
                listenable: _monthlyFee,
                builder: (context, _) => _feeHint(instruments, plans),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event),
                title: Text('Início: ${shortDateFormat.format(_startDate)}'),
                trailing: const Icon(Icons.edit_calendar),
                onTap: _pickStartDate,
              ),
              DropdownButtonFormField<int>(
                key: ValueKey('due-$_dueDay'),
                initialValue: _dueDay,
                decoration: const InputDecoration(
                  labelText: 'Dia do vencimento',
                  helperText: 'Por padrão, o dia em que o aluno começou',
                ),
                items: [for (var d = 1; d <= 31; d++) DropdownMenuItem(value: d, child: Text('Dia $d'))],
                onChanged: (v) => setState(() => _dueDay = v!),
              ),
              if (_isEditing)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Matrícula ativa'),
                  subtitle: const Text('Desligue quando o aluno parar este instrumento'),
                  value: _active,
                  onChanged: (v) => setState(() => _active = v),
                ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.save),
                label: Text(_saving ? 'Salvando…' : 'Salvar'),
              ),
            ]),
          );
        },
      ),
    );
  }
}

class _SlotsField extends StatelessWidget {
  const _SlotsField({
    required this.slots,
    required this.classesPerWeek,
    required this.required,
    required this.canAdd,
    required this.details,
    required this.onRemove,
    required this.onPick,
    required this.onCreate,
  });
  final List<Map<String, dynamic>> slots;
  final int? classesPerWeek;
  final bool required;
  final bool canAdd;
  final String Function(Map<String, dynamic>) details;
  final void Function(int id) onRemove;
  final VoidCallback onPick;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final needed = classesPerWeek;
    return FormField<int>(
      validator: (_) {
        if (!required || needed == null || slots.length == needed) return null;
        return needed == 1 ? 'Escolha 1 horário' : 'Escolha $needed horários';
      },
      builder: (field) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Horários', style: theme.textTheme.titleMedium),
        Text(
          !canAdd
              ? 'Escolha o professor para ver os horários dele'
              : needed == null
                  ? 'Escolha o plano para saber quantos horários'
                  : '${slots.length} de $needed por semana',
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        for (final s in slots) ...[
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              title: Text(formatSlotTime(s)),
              subtitle: Text(details(s)),
              trailing: IconButton(
                tooltip: 'Tirar horário',
                icon: const Icon(Icons.close),
                onPressed: () => onRemove(s['id']),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        Wrap(spacing: 8, children: [
          OutlinedButton.icon(
            onPressed: canAdd ? onPick : null,
            icon: const Icon(Icons.schedule),
            label: const Text('Escolher horário'),
          ),
          TextButton.icon(
            onPressed: canAdd ? onCreate : null,
            icon: const Icon(Icons.add),
            label: const Text('Criar horário'),
          ),
        ]),
        if (field.hasError)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(field.errorText!,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
          ),
      ]),
    );
  }
}
