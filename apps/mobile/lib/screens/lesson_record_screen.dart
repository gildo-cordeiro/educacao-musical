import 'package:material_ui/material_ui.dart';

import '../domain/lessons.dart';
import '../formatters.dart';
import '../main.dart';
import '../utils.dart';
import 'makeup_form_screen.dart';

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

const makeupSelect =
    'id, date, start_time, duration_min, status, report, room_id, room:rooms(name), attendance(student_id, status)';

/// The make-ups scheduled for this lesson's absences (ADR 0023).
Future<List<Map<String, dynamic>>> loadLessonMakeups(int lessonId) =>
    supabase.from('lessons').select(makeupSelect).eq('makeup_for_id', lessonId).neq('status', 'cancelled');

Future<void> unscheduleLessonMakeup(int lessonId, int studentId) =>
    supabase.rpc('unschedule_makeup', params: {'p_lesson': lessonId, 'p_student': studentId});

/// Attendance and report of one lesson. Teachers open their own lessons (RLS); the owner opens any.
class LessonRecordScreen extends StatefulWidget {
  const LessonRecordScreen({
    super.key,
    required this.lesson,
    required this.holiday,
    this.showTeacher = false,
    this.save = saveLessonRecord,
    this.loadMakeups = loadLessonMakeups,
    this.unscheduleMakeup = unscheduleLessonMakeup,
    this.openMakeupForm,
    this.today,
  });
  final Map<String, dynamic> lesson;
  final bool holiday;
  final bool showTeacher;

  /// Tests pass fakes here.
  final SaveLessonRecord save;
  final Future<List<Map<String, dynamic>>> Function(int lessonId) loadMakeups;
  final Future<void> Function(int lessonId, int studentId) unscheduleMakeup;

  /// Opens the make-up form for a student; true when it saved. Defaults to [MakeupFormScreen].
  final Future<bool> Function(int studentId, String studentName, Map<String, dynamic>? makeup)? openMakeupForm;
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

  // A make-up hangs on a saved "Falta com reposição", not on a choice made on this screen and not saved yet.
  late final Map<Object?, Object?> _savedStatus = {for (final r in _rows) r['student_id']: r['status']};
  late Future<Map<int, Map<String, dynamic>>> _makeups = _loadMakeups();
  bool _makeupsChanged = false;

  bool get _cancelled => widget.lesson['status'] == 'cancelled';

  @override
  void dispose() {
    for (final c in _notes) {
      c.dispose();
    }
    _report.dispose();
    super.dispose();
  }

  Future<Map<int, Map<String, dynamic>>> _loadMakeups() async => _savedStatus.containsValue('absent_makeup')
      ? makeupsByStudent(await widget.loadMakeups(widget.lesson['id']))
      : {};

  void _reloadMakeups() {
    setState(() {
      _makeupsChanged = true;
      _makeups = _loadMakeups();
    });
  }

  Future<bool> _openMakeupForm(int studentId, String name, Map<String, dynamic>? makeup) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => MakeupFormScreen(lesson: widget.lesson, studentId: studentId, studentName: name, makeup: makeup),
    ));
    return saved == true;
  }

  Future<void> _editMakeup(Map<String, dynamic> row, Map<String, dynamic>? makeup) async {
    final open = widget.openMakeupForm ?? _openMakeupForm;
    if (await open(row['student_id'], row['name'], makeup) && mounted) _reloadMakeups();
  }

  Future<void> _unschedule(Map<String, dynamic> row) async {
    try {
      await widget.unscheduleMakeup(widget.lesson['id'], row['student_id']);
      if (mounted) _reloadMakeups();
    } catch (e) {
      if (mounted) showError(context, e);
    }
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
    final makeupFor = makeupForLabel(lesson);
    // The day's list reloads when this screen pops true, also after a make-up changed.
    return PopScope(
      canPop: !_makeupsChanged,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(true);
      },
      child: Scaffold(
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
            if (makeupFor != null)
              Text(makeupFor, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.primary)),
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
                makeup: _savedStatus[row['student_id']] == 'absent_makeup'
                    ? _MakeupLine(
                        makeups: _makeups,
                        studentId: row['student_id'],
                        onSchedule: (makeup) => _editMakeup(row, makeup),
                        onUnschedule: () => _unschedule(row),
                      )
                    : row['status'] == 'absent_makeup' && _blocked == null
                    ? Text('Salve a presença para agendar a reposição.', style: theme.textTheme.bodySmall)
                    : null,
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
      ),
    );
  }
}

/// Under a saved "Falta com reposição": the make-up's date, or a button to schedule it.
class _MakeupLine extends StatelessWidget {
  const _MakeupLine({
    required this.makeups,
    required this.studentId,
    required this.onSchedule,
    required this.onUnschedule,
  });
  final Future<Map<int, Map<String, dynamic>>> makeups;
  final int studentId;
  final ValueChanged<Map<String, dynamic>?> onSchedule;
  final VoidCallback onUnschedule;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<Map<int, Map<String, dynamic>>>(
      future: makeups,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const LinearProgressIndicator();
        if (snap.hasError) return const Text(loadErrorMessage);
        final makeup = snap.data![studentId];
        if (makeup == null) {
          return Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => onSchedule(null),
              icon: const Icon(Icons.event),
              label: const Text('Agendar reposição'),
            ),
          );
        }
        final editable = makeupEditable(makeup);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(editable ? 'Reposição agendada' : 'Reposição registrada',
              style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
          Text(makeupSummary(makeup), style: theme.textTheme.bodyMedium),
          if (editable)
            Wrap(spacing: 8, children: [
              TextButton(onPressed: () => onSchedule(makeup), child: const Text('Remarcar')),
              TextButton(onPressed: onUnschedule, child: const Text('Desmarcar')),
            ]),
        ]);
      },
    );
  }
}

class _StudentAttendance extends StatelessWidget {
  const _StudentAttendance({
    required this.row,
    required this.note,
    required this.enabled,
    required this.onStatus,
    this.makeup,
  });
  final Map<String, dynamic> row;
  final TextEditingController note;
  final bool enabled;
  final ValueChanged<String> onStatus;
  final Widget? makeup;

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
          if (makeup != null) ...[const SizedBox(height: 12), makeup!],
        ]),
      ),
    );
  }
}
