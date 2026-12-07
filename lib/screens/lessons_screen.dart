import 'package:material_ui/material_ui.dart';

import '../domain/lessons.dart';
import '../formatters.dart';
import '../main.dart';
import '../utils.dart';
import 'holiday_dialog.dart';
import 'lesson_record_screen.dart';

typedef LessonDay = ({List<Map<String, dynamic>> lessons, Map<String, dynamic>? holiday});

const lessonSelect =
    'id, date, start_time, duration_min, status, report, room_id, makeup_for_id, '
    'teacher:teachers(name), room:rooms(name), '
    'attendance(student_id, status, note, student:students(name))';

// ADR 0021: opening a day is what creates its lessons. RLS shows a teacher only their own.
Future<LessonDay> loadLessonDay(DateTime day) async {
  final date = toDbDate(day);
  await supabase.rpc('generate_lessons', params: {'p_date': date});
  final lessons = await supabase.from('lessons').select(lessonSelect).eq('date', date);
  await addMakeupOrigins(lessons);
  final holiday = await supabase.from('holidays').select().eq('date', date).maybeSingle();
  return (lessons: lessons..sort(compareLessons), holiday: holiday);
}

/// Puts the missed lesson's date on each make-up (ADR 0023), as `makeup_for: {date}`.
Future<void> addMakeupOrigins(List<Map<String, dynamic>> lessons) async {
  final ids = {for (final l in lessons) ?l['makeup_for_id']};
  if (ids.isEmpty) return;
  final origins = await supabase.from('lessons').select('id, date').inFilter('id', ids.toList());
  final dates = {for (final o in origins) o['id']: o['date']};
  for (final l in lessons) {
    if (dates[l['makeup_for_id']] case final date?) l['makeup_for'] = {'date': date};
  }
}

class LessonsScreen extends StatefulWidget {
  const LessonsScreen({super.key, required this.isOwner, this.loadDay = loadLessonDay, this.today});
  final bool isOwner;

  /// Tests pass fakes here.
  final Future<LessonDay> Function(DateTime day) loadDay;
  final DateTime? today;

  @override
  State<LessonsScreen> createState() => _LessonsScreenState();
}

class _LessonsScreenState extends State<LessonsScreen> {
  late final DateTime _today = dateOnly(widget.today ?? DateTime.now());
  late DateTime _day = _today;
  late Future<LessonDay> _lessons;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _lessons = widget.loadDay(_day);
    });
  }

  void _goTo(DateTime day) {
    _day = dateOnly(day);
    _reload();
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(_today.year - 1),
      lastDate: DateTime(_today.year + 1, 12, 31),
    );
    if (picked != null) _goTo(picked);
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
      if (mounted) _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _setCancelled(Map<String, dynamic> lesson, bool cancelled) => _run(() => supabase
      .from('lessons')
      .update({'status': cancelled ? 'cancelled' : 'scheduled'})
      .eq('id', lesson['id']));

  Future<void> _open(Map<String, dynamic> lesson, bool holiday) async {
    if (await openLessonRecord(context, lesson, holiday: holiday, showTeacher: widget.isOwner) && mounted) _reload();
  }

  Future<void> _removeHoliday() => _run(() => supabase.from('holidays').delete().eq('date', toDbDate(_day)));

  Future<void> _markHoliday() async {
    final saved = await showDialog<bool>(context: context, builder: (_) => HolidayDialog(date: _day));
    if (saved == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.isOwner ? 'Aulas do dia' : 'Minhas aulas')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
          child: Row(children: [
            IconButton(
              tooltip: 'Dia anterior',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => _goTo(_day.subtract(const Duration(days: 1))),
            ),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _pickDay,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(children: [
                    Text(dayLabel(_day, _today),
                        style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
                    Text(formatLongDate(_day),
                        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  ]),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Próximo dia',
              icon: const Icon(Icons.chevron_right),
              onPressed: () => _goTo(_day.add(const Duration(days: 1))),
            ),
          ]),
        ),
        if (_day != _today) TextButton(onPressed: () => _goTo(_today), child: const Text('Voltar para hoje')),
        Expanded(
          child: FutureBuilder<LessonDay>(
            future: _lessons,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError) {
                return Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Text(loadErrorMessage, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: _reload, child: const Text('Tentar de novo')),
                  ]),
                );
              }
              final day = snap.data!;
              return RefreshIndicator(
                onRefresh: () {
                  _reload();
                  return _lessons.then((_) {}, onError: (_) {});
                },
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                  children: [
                    if (day.holiday != null)
                      HolidayCard(holiday: day.holiday!, onRemove: widget.isOwner ? _removeHoliday : null)
                    else if (widget.isOwner)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: _markHoliday,
                          icon: const Icon(Icons.celebration),
                          label: const Text('Marcar feriado'),
                        ),
                      ),
                    const SizedBox(height: 8),
                    LessonList(
                      lessons: day.lessons,
                      holiday: day.holiday != null,
                      showTeacher: widget.isOwner,
                      onSetCancelled: widget.isOwner ? _setCancelled : null,
                      onOpen: (lesson) => _open(lesson, day.holiday != null),
                      emptyText: 'Nenhuma aula neste dia.',
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

/// Opens the lesson's attendance and report; true when something was saved.
Future<bool> openLessonRecord(BuildContext context, Map<String, dynamic> lesson,
    {required bool holiday, bool showTeacher = false}) async {
  final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
    builder: (_) => LessonRecordScreen(lesson: lesson, holiday: holiday, showTeacher: showTeacher),
  ));
  return saved == true;
}

/// Today's lessons on the teacher's home screen.
class TodayLessons extends StatefulWidget {
  const TodayLessons({super.key, this.loadDay = loadLessonDay});

  /// Tests pass fakes here.
  final Future<LessonDay> Function(DateTime day) loadDay;

  @override
  State<TodayLessons> createState() => _TodayLessonsState();
}

class _TodayLessonsState extends State<TodayLessons> {
  late Future<LessonDay> _lessons = widget.loadDay(dateOnly(DateTime.now()));

  void _reload() {
    setState(() {
      _lessons = widget.loadDay(dateOnly(DateTime.now()));
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Aulas de hoje', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
      const SizedBox(height: 8),
      FutureBuilder<LessonDay>(
        future: _lessons,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Column(children: [
              const Text(loadErrorMessage, textAlign: TextAlign.center),
              TextButton(onPressed: _reload, child: const Text('Tentar de novo')),
            ]);
          }
          final day = snap.data!;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (day.holiday != null) ...[
              HolidayCard(holiday: day.holiday!),
              const SizedBox(height: 8),
            ],
            LessonList(
              lessons: day.lessons,
              holiday: day.holiday != null,
              emptyText: 'Nenhuma aula hoje.',
              onOpen: (lesson) async {
                if (await openLessonRecord(context, lesson, holiday: day.holiday != null) && mounted) _reload();
              },
            ),
          ]);
        },
      ),
    ]);
  }
}

class HolidayCard extends StatelessWidget {
  const HolidayCard({super.key, required this.holiday, this.onRemove});
  final Map<String, dynamic> holiday;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final name = holiday['name'] as String?;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: Icon(Icons.celebration, color: Theme.of(context).colorScheme.primary),
        title: Text(name == null ? 'Feriado' : 'Feriado: $name'),
        subtitle: const Text('As aulas do dia contam como dadas.'),
        trailing: onRemove == null ? null : TextButton(onPressed: onRemove, child: const Text('Desmarcar')),
      ),
    );
  }
}

class LessonList extends StatelessWidget {
  const LessonList({
    super.key,
    required this.lessons,
    required this.holiday,
    required this.emptyText,
    this.showTeacher = false,
    this.onSetCancelled,
    this.onOpen,
  });
  final List<Map<String, dynamic>> lessons;
  final bool holiday;
  final String emptyText;
  final bool showTeacher;

  /// Only the owner can cancel; null hides the menu.
  final void Function(Map<String, dynamic> lesson, bool cancelled)? onSetCancelled;
  final void Function(Map<String, dynamic> lesson)? onOpen;

  @override
  Widget build(BuildContext context) {
    if (lessons.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(emptyText, textAlign: TextAlign.center),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, lesson) in lessons.indexed) ...[
        if (i > 0) const SizedBox(height: 8),
        _LessonTile(
          lesson: lesson,
          holiday: holiday,
          showTeacher: showTeacher,
          onSetCancelled: onSetCancelled,
          onOpen: onOpen,
        ),
      ],
    ]);
  }
}

class _LessonTile extends StatelessWidget {
  const _LessonTile({
    required this.lesson,
    required this.holiday,
    required this.showTeacher,
    required this.onSetCancelled,
    required this.onOpen,
  });
  final Map<String, dynamic> lesson;
  final bool holiday;
  final bool showTeacher;
  final void Function(Map<String, dynamic> lesson, bool cancelled)? onSetCancelled;
  final void Function(Map<String, dynamic> lesson)? onOpen;

  @override
  Widget build(BuildContext context) {
    final status = lessonStatusLabel(lesson, holiday: holiday);
    final cancelled = lesson['status'] == 'cancelled';
    final students = lessonStudents(lesson);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onOpen == null ? null : () => onOpen!(lesson),
        title: Text('${lessonTimeRange(lesson)} · ${lesson['room']['name']}'),
        subtitle: Text([
          ?makeupForLabel(lesson),
          if (showTeacher) lesson['teacher']['name'],
          students.isEmpty ? 'Sem alunos' : students.join(', '),
        ].join('\n')),
        isThreeLine: showTeacher || lesson['makeup_for'] != null,
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (status != null) Chip(label: Text(status)),
          if (onSetCancelled != null)
            PopupMenuButton<bool>(
              tooltip: 'Opções da aula',
              onSelected: (value) => onSetCancelled!(lesson, value),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: !cancelled,
                  child: Text(cancelled ? 'Desfazer cancelamento' : 'Cancelar aula'),
                ),
              ],
            ),
        ]),
      ),
    );
  }
}
