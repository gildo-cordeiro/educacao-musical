import 'package:material_ui/material_ui.dart';

import '../domain/pricing.dart';
import '../formatters.dart';
import '../main.dart';
import '../utils.dart';

typedef EnrollmentFormOptions = List<List<Map<String, dynamic>>>;

class EnrollmentFormScreen extends StatefulWidget {
  const EnrollmentFormScreen({super.key, this.enrollment, this.prefill, this.loadOptions});
  final Map<String, dynamic>? enrollment;

  /// Student, instrument and teacher to start a new enrollment with (e.g. from a converted lead).
  final Map<String, dynamic>? prefill;

  /// Students, instruments, teachers and plans, in that order. Tests pass fakes here.
  final Future<EnrollmentFormOptions> Function()? loadOptions;

  @override
  State<EnrollmentFormScreen> createState() => _EnrollmentFormScreenState();
}

class _EnrollmentFormScreenState extends State<EnrollmentFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Future<EnrollmentFormOptions> _options;
  late int? _studentId = (widget.enrollment ?? widget.prefill)?['student_id'];
  late int? _instrumentId = (widget.enrollment ?? widget.prefill)?['instrument_id'];
  late int? _teacherId = (widget.enrollment ?? widget.prefill)?['teacher_id'];
  late int? _planId = widget.enrollment?['plan_id'];
  late DateTime _startDate = widget.enrollment == null
      ? DateTime.now()
      : DateTime.parse(widget.enrollment!['start_date']);
  late int _dueDay = widget.enrollment?['due_day'] ?? DateTime.now().day;
  late bool _active = (widget.enrollment?['status'] ?? 'active') == 'active';
  late final _monthlyFee =
      TextEditingController(text: _initialFee());
  bool _saving = false;

  bool get _isEditing => widget.enrollment != null;

  @override
  void initState() {
    super.initState();
    _options = widget.loadOptions?.call() ?? _loadFromDatabase();
  }

  String _initialFee() {
    final fee = widget.enrollment?['monthly_fee'];
    return fee == null ? '' : formatDecimalInput(fee);
  }

  Future<EnrollmentFormOptions> _loadFromDatabase() {
    return Future.wait([
      supabase.from('students').select('id, name').or(_activeOrCurrent('student_id')).order('name'),
      supabase.from('instruments').select().order('name'),
      supabase
          .from('teachers')
          .select('id, name, teacher_instruments(instrument_id)')
          .or(_activeOrCurrent('teacher_id'))
          .order('name'),
      supabase.from('plans').select().order('classes_per_week'),
    ]);
  }

  // An enrollment (or prefill) whose student or teacher became inactive must still show them.
  String _activeOrCurrent(String column) {
    final currentId = (widget.enrollment ?? widget.prefill)?[column];
    return currentId == null ? 'active.eq.true' : 'active.eq.true,id.eq.$currentId';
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

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final data = {
      'student_id': _studentId,
      'instrument_id': _instrumentId,
      'teacher_id': _teacherId,
      'plan_id': _planId,
      'monthly_fee': parseDecimal(_monthlyFee.text),
      'start_date': toDbDate(_startDate),
      'due_day': _dueDay,
      'status': _active ? 'active' : 'ended',
    };
    try {
      if (_isEditing) {
        await supabase.from('enrollments').update(data).eq('id', widget.enrollment!['id']);
      } else {
        await supabase.from('enrollments').insert(data);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _required(Object? value) => value == null ? 'Obrigatório' : null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Editar matrícula' : 'Nova matrícula')),
      body: FutureBuilder<EnrollmentFormOptions>(
        future: _options,
        builder: (context, snap) {
          if (snap.hasError) return const Center(child: Text(loadErrorMessage));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final [students, instruments, teachers, plans] = snap.data!;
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
                onChanged: (v) => setState(() => _teacherId = v),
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
              const SizedBox(height: 12),
              TextFormField(
                controller: _monthlyFee,
                decoration: const InputDecoration(
                  labelText: 'Mensalidade *',
                  prefixText: r'R$ ',
                  helperText: 'Sugerida pelo plano e instrumento; pode ajustar',
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (v) {
                  final fee = parseDecimal(v);
                  return (fee == null || fee <= 0) ? 'Informe um valor maior que zero' : null;
                },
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
