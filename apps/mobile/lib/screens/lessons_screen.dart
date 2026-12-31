import 'package:material_ui/material_ui.dart';

import '../api/lessons_api.dart';
import '../domain/lessons.dart';
import '../formatters.dart';
import '../utils.dart';
import 'lesson_record_screen.dart';

/// Opens the lesson's attendance and report; true when something was saved.
Future<bool> openLessonRecord(BuildContext context, Map<String, dynamic> lesson,
    {required bool holiday, bool showTeacher = false, bool canMakeup = true}) async {
  final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
    builder: (_) => LessonRecordScreen(lesson: lesson, holiday: holiday, showTeacher: showTeacher, canMakeup: canMakeup),
  ));
  return saved == true;
}

/// Today's lessons on the teacher's home screen.
class TodayLessons extends StatefulWidget {
  const TodayLessons({super.key, this.loadDay = loadLessonDay, this.canMakeup = true});
  final bool canMakeup;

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
                if (await openLessonRecord(context, lesson, holiday: day.holiday != null, canMakeup: widget.canMakeup) && mounted) _reload();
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
  const LessonList({super.key, required this.lessons, required this.holiday, required this.emptyText, this.onOpen});
  final List<Map<String, dynamic>> lessons;
  final bool holiday;
  final String emptyText;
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
        _LessonTile(lesson: lesson, holiday: holiday, onOpen: onOpen),
      ],
    ]);
  }
}

class _LessonTile extends StatelessWidget {
  const _LessonTile({required this.lesson, required this.holiday, required this.onOpen});
  final Map<String, dynamic> lesson;
  final bool holiday;
  final void Function(Map<String, dynamic> lesson)? onOpen;

  @override
  Widget build(BuildContext context) {
    final status = lessonStatusLabel(lesson, holiday: holiday);
    final students = lessonStudents(lesson);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onOpen == null ? null : () => onOpen!(lesson),
        title: Text('${lessonTimeRange(lesson)} · ${lesson['room']['name']}'),
        subtitle: Text([
          ?makeupForLabel(lesson),
          students.isEmpty ? 'Sem alunos' : students.join(', '),
        ].join('\n')),
        isThreeLine: lesson['makeup_for'] != null,
        trailing: status == null ? null : Chip(label: Text(status)),
      ),
    );
  }
}
