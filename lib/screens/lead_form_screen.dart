import 'package:material_ui/material_ui.dart';

import '../formatters.dart';
import '../main.dart';
import '../utils.dart';
import 'enrollment_form_screen.dart';
import 'leads_screen.dart';
import 'student_form_screen.dart';
import 'delete_button.dart';

class LeadFormScreen extends StatefulWidget {
  const LeadFormScreen({super.key, this.lead, required this.instruments, required this.teachers});
  final Map<String, dynamic>? lead;
  final List instruments;
  final List teachers;

  @override
  State<LeadFormScreen> createState() => _LeadFormScreenState();
}

class _LeadFormScreenState extends State<LeadFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.lead?['name']);
  late final _phone = TextEditingController(text: formatStoredPhone(widget.lead?['phone']));
  late int? _instrumentId = widget.lead?['instrument_id'];
  late int? _teacherId = widget.lead?['teacher_id'];
  late DateTime? _trialAt = widget.lead == null ? null : trialClassAt(widget.lead!);
  late String _status = widget.lead?['status'] ?? 'scheduled';
  bool _saving = false;

  bool get _isEditing => widget.lead != null;
  bool get _isEnrolled => widget.lead?['status'] == 'enrolled';

  bool _teaches(Map t, int? instrumentId) =>
      instrumentId == null ||
      (t['teacher_instruments'] as List).any((ti) => ti['instrument_id'] == instrumentId);

  // A teacher already saved on the lead stays listed even if now inactive.
  List get _teacherChoices => widget.teachers
      .where((t) => t['id'] == _teacherId || (t['active'] == true && _teaches(t, _instrumentId)))
      .toList();

  void _changeInstrument(int? id) {
    setState(() {
      _instrumentId = id;
      final teacher = widget.teachers.where((t) => t['id'] == _teacherId).firstOrNull;
      if (teacher != null && !_teaches(teacher, id)) _teacherId = null;
    });
  }

  Future<void> _pickTrialAt() async {
    final now = DateTime.now();
    final initial = _trialAt ?? now;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(initial.year - 1),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: _trialAt == null ? const TimeOfDay(hour: 14, minute: 0) : TimeOfDay.fromDateTime(_trialAt!),
    );
    if (time == null) return;
    setState(() => _trialAt = DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final data = {
        'name': _name.text.trim(),
        'phone': emptyToNull(_phone.text),
        'instrument_id': _instrumentId,
        'teacher_id': _teacherId,
        'trial_class_at': _trialAt!.toUtc().toIso8601String(),
        if (!_isEnrolled) 'status': _status,
      };
      if (_isEditing) {
        await supabase.from('leads').update(data).eq('id', widget.lead!['id']);
      } else {
        await supabase.from('leads').insert(data);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showError(context, e, onRetry: _save);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _convertToStudent() async {
    final lead = widget.lead!;
    final studentId = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => StudentFormScreen(lead: {
          ...lead,
          'name': _name.text.trim(),
          'phone': emptyToNull(_phone.text),
        }),
      ),
    );
    if (studentId == null || !mounted) return;
    final enrolled = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => EnrollmentFormScreen(prefill: {
        'student_id': studentId,
        'instrument_id': _instrumentId,
        'teacher_id': _teacherId,
      }),
    ));
    if (!mounted) return;
    if (enrolled != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aluno cadastrado. Falta fazer a matrícula em Matrículas.')),
      );
    }
    Navigator.of(context).pop(true);
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Editar interessado' : 'Novo interessado'),
        actions: [
          if (_isEditing)
            DeleteButton(
              what: 'o interessado ${widget.lead!['name']}',
              delete: deleteRow('leads', widget.lead!['id']),
              inUseMessage: 'Este interessado está ligado a outros dados e não pode ser excluído.',
            ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Nome *'),
            textCapitalization: TextCapitalization.words,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o nome' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phone,
            decoration: const InputDecoration(labelText: 'Telefone / WhatsApp'),
            keyboardType: TextInputType.phone,
            inputFormatters: phoneInputFormatters,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: _instrumentId,
            decoration: const InputDecoration(labelText: 'Instrumento'),
            items: [
              for (final i in widget.instruments)
                DropdownMenuItem(value: i['id'] as int, child: Text(i['name'])),
            ],
            onChanged: _changeInstrument,
          ),
          const SizedBox(height: 12),
          FormField<DateTime>(
            validator: (_) => _trialAt == null ? 'Escolha o dia e a hora da aula' : null,
            builder: (field) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text(_trialAt == null ? 'Dia e hora da aula experimental *' : formatDateTime(_trialAt!)),
              subtitle: field.hasError
                  ? Text(field.errorText!, style: TextStyle(color: Theme.of(context).colorScheme.error))
                  : const Text('Cerca de 30 minutos'),
              trailing: const Icon(Icons.edit_calendar),
              onTap: _pickTrialAt,
            ),
          ),
          DropdownButtonFormField<int>(
            key: ValueKey(_instrumentId),
            initialValue: _teacherId,
            decoration: const InputDecoration(labelText: 'Professor'),
            items: [
              for (final t in _teacherChoices)
                DropdownMenuItem(value: t['id'] as int, child: Text(t['name'])),
            ],
            onChanged: (v) => setState(() => _teacherId = v),
          ),
          if (_isEditing) ...[
            const SizedBox(height: 12),
            if (_isEnrolled)
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.check_circle),
                title: Text('Matriculado'),
              )
            else
              DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'Resultado'),
                items: [
                  for (final s in ['scheduled', 'attended', 'dropped'])
                    DropdownMenuItem(value: s, child: Text(leadStatusLabels[s]!)),
                ],
                onChanged: (v) => setState(() => _status = v!),
              ),
          ],
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.save),
            label: Text(_saving ? 'Salvando…' : 'Salvar'),
          ),
          if (_isEditing && !_isEnrolled) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _saving ? null : _convertToStudent,
              icon: const Icon(Icons.school),
              label: const Text('Converter em aluno'),
            ),
          ],
        ]),
      ),
    );
  }
}
