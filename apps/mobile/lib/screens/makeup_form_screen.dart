import 'package:material_ui/material_ui.dart';

import '../formatters.dart';
import '../main.dart';
import '../utils.dart';

typedef ScheduleMakeup = Future<void> Function(int lessonId, int studentId, String date, String startTime, int roomId);

// ADR 0023: the database checks the absence, the date and whether the teacher and room are free.
Future<void> scheduleMakeup(int lessonId, int studentId, String date, String startTime, int roomId) => supabase.rpc(
  'schedule_makeup',
  params: {'p_lesson': lessonId, 'p_student': studentId, 'p_date': date, 'p_start': startTime, 'p_room': roomId},
);

Future<List<Map<String, dynamic>>> loadRoomOptions() => supabase.from('rooms').select('id, name').order('name');

/// Schedules (or moves, when [makeup] is given) the make-up of [studentName]'s absence from [lesson].
/// Pops true when saved.
class MakeupFormScreen extends StatefulWidget {
  const MakeupFormScreen({
    super.key,
    required this.lesson,
    required this.studentId,
    required this.studentName,
    this.makeup,
    this.loadRooms = loadRoomOptions,
    this.save = scheduleMakeup,
    this.today,
  });
  final Map<String, dynamic> lesson;
  final int studentId;
  final String studentName;
  final Map<String, dynamic>? makeup;

  /// Tests pass fakes here.
  final Future<List<Map<String, dynamic>>> Function() loadRooms;
  final ScheduleMakeup save;
  final DateTime? today;

  @override
  State<MakeupFormScreen> createState() => _MakeupFormScreenState();
}

class _MakeupFormScreenState extends State<MakeupFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Future<List<Map<String, dynamic>>> _rooms = widget.loadRooms();
  late final DateTime _missedDate = DateTime.parse(widget.lesson['date']);
  late DateTime? _date = widget.makeup == null ? null : DateTime.parse(widget.makeup!['date']);
  late String? _startTime = widget.makeup == null ? null : formatDbTime(widget.makeup!['start_time']);
  late int? _roomId = widget.makeup?['room_id'] ?? widget.lesson['room_id'];
  bool _saving = false;

  Future<void> _pickDate() async {
    final today = dateOnly(widget.today ?? DateTime.now());
    final first = _missedDate.isAfter(today) ? _missedDate : today;
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? first,
      firstDate: _date != null && _date!.isBefore(first) ? _date! : first,
      lastDate: DateTime(first.year + 1, first.month, first.day),
    );
    if (picked != null && mounted) setState(() => _date = picked);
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
    if (picked != null && mounted) setState(() => _startTime = formatHourMinute(picked.hour, picked.minute));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.save(widget.lesson['id'], widget.studentId, toDbDate(_date!), _startTime!, _roomId!);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _required(Object? value) => value == null ? 'Obrigatório' : null;

  Widget _pickerField({
    required String label,
    required String? value,
    required IconData icon,
    required VoidCallback onTap,
    String? helper,
  }) => FormField<String>(
    validator: (_) => _required(value),
    builder: (field) => InkWell(
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          helperText: helper,
          errorText: field.errorText,
          suffixIcon: Icon(icon),
        ),
        isEmpty: value == null,
        child: Text(value ?? ''),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.makeup == null ? 'Agendar reposição' : 'Remarcar reposição')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _rooms,
        builder: (context, snap) {
          if (snap.hasError) return const Center(child: Text(loadErrorMessage));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final rooms = snap.data!;
          if (!rooms.any((r) => r['id'] == _roomId)) _roomId = null;
          return Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(widget.studentName, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
                Text(
                  'Falta em ${formatLongDate(_missedDate)}',
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                _pickerField(
                  label: 'Data *',
                  value: _date == null ? null : '${weekdayOf(_date!)}, ${shortDateFormat.format(_date!)}',
                  icon: Icons.calendar_today,
                  onTap: _pickDate,
                ),
                const SizedBox(height: 12),
                _pickerField(
                  label: 'Início *',
                  value: _startTime,
                  icon: Icons.access_time,
                  onTap: _pickStartTime,
                  helper: 'Mesma duração da aula perdida',
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _roomId,
                  decoration: const InputDecoration(labelText: 'Sala *'),
                  items: [for (final r in rooms) DropdownMenuItem(value: r['id'], child: Text(r['name']))],
                  onChanged: (v) => setState(() => _roomId = v),
                  validator: _required,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.event_available),
                  label: Text(_saving ? 'Salvando...' : 'Salvar'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
