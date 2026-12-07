import 'package:material_ui/material_ui.dart';

import '../domain/lessons.dart';
import '../formatters.dart';
import '../main.dart';
import '../utils.dart';

typedef SaveLessonRecord = Future<void> Function(int lessonId, String report, List<Map<String, dynamic>> attendance);

// ADR 0022: one call saves the report and every student's attendance.
Future<void> saveLessonRecord(int lessonId, String report, List<Map<String, dynamic>> attendance) =>
    supabase.rpc('save_lesson_record', params: {
      'p_lesson': lessonId,
      'p_report': report,
      'p_attendance': [
        for (final a in attendance) {'student_id': a['student_id'], 'status': a['status'], 'note': a['note']},
      ],
    });

/// Attendance and report of one lesson. Teachers open their own lessons (RLS); the owner opens any.
class LessonRecordScreen extends StatefulWidget {
  const LessonRecordScreen({
    super.key,
    required this.lesson,
    required this.holiday,
    this.showTeacher = false,
    this.save = saveLessonRecord,
    this.today,
  });
  final Map<String, dynamic> lesson;
  final bool holiday;
  final bool showTeacher;

  /// Tests pass fakes here.
  final SaveLessonRecord save;
  final DateTime? today;

  @override
  State<LessonRecordScreen> createState() => _LessonRecordScreenState();
}

class _LessonRecordScreenState extends State<LessonRecordScreen> {
  late final List<Map<String, dynamic>> _rows = attendanceRows(widget.lesson);
  late final _notes = [for (final r in _rows) TextEditingController(text: r['note'])];
  late final _report = TextEditingController(text: widget.lesson['report']);
  late final String? _blocked =
      attendanceBlockedReason(widget.lesson, holiday: widget.holiday, today: widget.today ?? DateTime.now());
  bool _saving = false;

  bool get _cancelled => widget.lesson['status'] == 'cancelled';

  @override
  void dispose() {
    for (final c in _notes) {
      c.dispose();
    }
    _report.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.save(widget.lesson['id'], _report.text, [
        for (final (i, r) in _rows.indexed) {...r, 'note': _notes[i].text},
      ]);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lesson = widget.lesson;
    final warning = _blocked == null ? unmarkedWarning(_rows) : null;
    return Scaffold(
      appBar: AppBar(title: const Text('Registro da aula')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text('${lessonTimeRange(lesson)} · ${lesson['room']['name']}',
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
          Text(
            [
              formatLongDate(DateTime.parse(lesson['date'])),
              if (widget.showTeacher) lesson['teacher']['name'],
            ].join(' · '),
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          if (_blocked != null) ...[
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: Icon(Icons.info_outline, color: theme.colorScheme.primary),
                title: Text(_blocked),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text('Presença', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          if (_rows.isEmpty) const Text('Nenhum aluno nesta aula.'),
          for (final (i, row) in _rows.indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            _StudentAttendance(
              row: row,
              note: _notes[i],
              enabled: _blocked == null,
              onStatus: (status) => setState(() => row['status'] = status),
            ),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: _report,
            enabled: !_cancelled,
            minLines: 4,
            maxLines: 10,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Relatório da aula',
              hintText: 'O que foi visto, evolução, tarefa de casa',
              alignLabelWithHint: true,
            ),
          ),
          if (warning != null) ...[
            const SizedBox(height: 12),
            Text(warning, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving || _cancelled ? null : _save,
            child: Text(_saving ? 'Salvando...' : 'Salvar'),
          ),
        ],
      ),
    );
  }
}

class _StudentAttendance extends StatelessWidget {
  const _StudentAttendance({required this.row, required this.note, required this.enabled, required this.onStatus});
  final Map<String, dynamic> row;
  final TextEditingController note;
  final bool enabled;
  final ValueChanged<String> onStatus;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(row['name'], style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final MapEntry(key: status, value: label) in attendanceLabels.entries)
              ChoiceChip(
                label: Text(label),
                selected: row['status'] == status,
                onSelected: enabled ? (_) => onStatus(status) : null,
              ),
          ]),
          const SizedBox(height: 8),
          TextField(
            controller: note,
            enabled: enabled && row['status'] != null,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Observação', isDense: true),
          ),
        ]),
      ),
    );
  }
}
