import 'package:material_ui/material_ui.dart';

import 'lesson_record_screen.dart';

/// Opens the lesson's attendance and report; true when something was saved.
Future<bool> openLessonRecord(BuildContext context, Map<String, dynamic> lesson,
    {required bool holiday, bool showTeacher = false, bool canMakeup = true}) async {
  final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
    builder: (_) => LessonRecordScreen(lesson: lesson, holiday: holiday, showTeacher: showTeacher, canMakeup: canMakeup),
  ));
  return saved == true;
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
