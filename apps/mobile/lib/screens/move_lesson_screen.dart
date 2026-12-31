import 'package:material_ui/material_ui.dart';

import '../api/lessons_api.dart';
import '../domain/calendar.dart';
import '../formatters.dart';
import '../utils.dart';

typedef MoveLesson = Future<void> Function(
  int lessonId,
  String date,
  String startTime,
  int roomId,
);

/// Moves one lesson to another day, time or room; the weekly slot stays as it is. Pops true when saved.
class MoveLessonScreen extends StatefulWidget {
  const MoveLessonScreen({
    super.key,
    required this.lesson,
    required this.rooms,
    this.move = moveLesson,
    this.today,
  });

  final Map<String, dynamic> lesson;
  final List<Map<String, dynamic>> rooms;

  /// Tests pass fakes here.
  final MoveLesson move;
  final DateTime? today;

  @override
  State<MoveLessonScreen> createState() => _MoveLessonScreenState();
}

class _MoveLessonScreenState extends State<MoveLessonScreen> {
  late final DateTime _originalDate = DateTime.parse(widget.lesson['date']);
  late final String _originalTime = formatDbTime(widget.lesson['start_time']);
  late DateTime _date = _originalDate;
  late String _startTime = _originalTime;
  late int? _roomId =
      widget.rooms.any((r) => r['id'] == widget.lesson['room_id'])
      ? widget.lesson['room_id']
      : null;
  bool _saving = false;
  String? _error;

  bool get _unchanged =>
      sameDay(_date, _originalDate) &&
      _startTime == _originalTime &&
      _roomId == widget.lesson['room_id'];

  Future<void> _pickDate() async {
    final today = dateOnly(widget.today ?? DateTime.now());
    final first = _originalDate.isBefore(today) ? _originalDate : today;
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: first,
      lastDate: DateTime(today.year + 1, today.month, today.day),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _pickStartTime() async {
    final parts = _startTime.split(':').map(int.parse).toList();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: parts[0], minute: parts[1]),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() => _startTime = formatHourMinute(picked.hour, picked.minute));
    }
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.move(
        widget.lesson['id'],
        toDbDate(_date),
        _startTime,
        _roomId!,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _pickerField({
    required String label,
    required String value,
    required IconData icon,
    required VoidCallback onTap,
  }) => InkWell(
    onTap: onTap,
    child: InputDecorator(
      decoration: InputDecoration(labelText: label, suffixIcon: Icon(icon)),
      child: Text(value),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final lesson = widget.lesson;
    final students = lessonStudentNames(lesson).join(', ');
    return Scaffold(
      appBar: AppBar(title: const Text('Mover só esta aula')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            students.isEmpty ? 'Aula' : students,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            '${dayHeading(_originalDate)} · $_originalTime às ${endTimeOf(_originalTime, lesson['duration_min'])}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          _pickerField(
            label: 'Nova data *',
            value: '${weekdayOf(_date)}, ${shortDateFormat.format(_date)}',
            icon: Icons.calendar_today,
            onTap: _pickDate,
          ),
          const SizedBox(height: 12),
          _pickerField(
            label: 'Início *',
            value: _startTime,
            icon: Icons.access_time,
            onTap: _pickStartTime,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: _roomId,
            decoration: const InputDecoration(labelText: 'Sala *'),
            items: [
              for (final r in widget.rooms)
                DropdownMenuItem(value: r['id'], child: Text(r['name'])),
            ],
            onChanged: (v) => setState(() => _roomId = v),
          ),
          const SizedBox(height: 12),
          Text(
            'Professor: ${lesson['teacher']['name']}. A aula continua com ${lesson['duration_min']} minutos e os mesmos alunos.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'Só esta aula muda. O horário fixo de todas as semanas continua igual.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: scheme.error)),
          ],
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _saving || _unchanged || _roomId == null ? null : _save,
            icon: const Icon(Icons.event_repeat),
            label: Text(_saving ? 'Movendo...' : 'Mover aula'),
          ),
        ],
      ),
    );
  }
}
