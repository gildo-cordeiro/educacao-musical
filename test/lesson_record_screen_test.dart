import 'package:escola_musica/screens/lesson_record_screen.dart';
import 'package:escola_musica/utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> _lesson({String date = '2026-12-07', String status = 'scheduled', String? report}) => {
  'id': 7,
  'date': date,
  'start_time': '14:00:00',
  'duration_min': 60,
  'status': status,
  'report': report,
  'teacher': {'name': 'Ana'},
  'room': {'name': 'Sala 1'},
  'attendance': [
    {'student_id': 2, 'status': null, 'note': null, 'student': {'name': 'Caio'}},
    {'student_id': 1, 'status': 'present', 'note': 'Chegou cedo', 'student': {'name': 'Bia'}},
  ],
};

void main() {
  final today = DateTime(2026, 12, 7, 15);

  Future<List<Object>> pumpScreen(WidgetTester tester, Map<String, dynamic> lesson,
      {bool holiday = false, bool showTeacher = false, Object? error}) async {
    final saved = <Object>[];
    tester.view
      ..physicalSize = const Size(800, 2000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: LessonRecordScreen(
        lesson: lesson,
        holiday: holiday,
        showTeacher: showTeacher,
        today: today,
        save: (id, report, attendance) async {
          if (error != null) throw error;
          saved.addAll([id, report, attendance]);
        },
      ),
    ));
    return saved;
  }

  ChoiceChip chip(WidgetTester tester, String label, {int index = 0}) =>
      tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label).at(index));

  testWidgets('shows the lesson, its students by name and what was saved', (tester) async {
    await pumpScreen(tester, _lesson(report: 'Escalas'), showTeacher: true);
    expect(find.text('14:00 às 15:00 · Sala 1'), findsOneWidget);
    expect(find.text('7 de dezembro de 2026 · Ana'), findsOneWidget);
    expect(find.text('Escalas'), findsOneWidget);
    expect(find.text('Chegou cedo'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Bia')).dy, lessThan(tester.getTopLeft(find.text('Caio')).dy));
    expect(chip(tester, 'Presente').selected, isTrue);
    expect(chip(tester, 'Presente', index: 1).selected, isFalse);
    expect(find.text('Falta marcar a presença de 1 aluno.'), findsOneWidget);
    final notes = tester.widgetList<TextField>(find.widgetWithText(TextField, 'Observação')).toList();
    expect(notes.map((n) => n.enabled), [true, false], reason: 'a note goes with a mark');
  });

  testWidgets('saves attendance, notes and the report together', (tester) async {
    final saved = await pumpScreen(tester, _lesson());
    await tester.tap(find.text('Falta com reposição').at(1));
    await tester.pump();
    expect(find.text('Falta marcar a presença de 1 aluno.'), findsNothing);
    await tester.enterText(find.widgetWithText(TextField, 'Observação').at(1), 'Viajou');
    await tester.enterText(find.widgetWithText(TextField, 'Relatório da aula'), 'Arpejos; tarefa: escala de Dó');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(saved, [
      7,
      'Arpejos; tarefa: escala de Dó',
      [
        {'student_id': 1, 'name': 'Bia', 'status': 'present', 'note': 'Chegou cedo'},
        {'student_id': 2, 'name': 'Caio', 'status': 'absent_makeup', 'note': 'Viajou'},
      ],
    ]);
  });

  testWidgets('a future lesson takes a report but no attendance yet', (tester) async {
    await pumpScreen(tester, _lesson(date: '2026-12-14'));
    expect(find.text('A presença pode ser marcada a partir do dia da aula.'), findsOneWidget);
    expect(chip(tester, 'Falta').onSelected, isNull);
    expect(find.text('Falta marcar a presença de 1 aluno.'), findsNothing);
    expect(tester.widget<TextField>(find.widgetWithText(TextField, 'Relatório da aula')).enabled, isTrue);
  });

  testWidgets('a cancelled lesson cannot be recorded', (tester) async {
    await pumpScreen(tester, _lesson(status: 'cancelled'));
    expect(find.text('Aula cancelada: não há presença para marcar.'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Salvar')).onPressed, isNull);
  });

  testWidgets('a holiday blocks attendance', (tester) async {
    await pumpScreen(tester, _lesson(), holiday: true);
    expect(find.text('Feriado: não há presença para marcar.'), findsOneWidget);
    expect(chip(tester, 'Presente').onSelected, isNull);
  });

  testWidgets('shows the error and stays open when saving fails', (tester) async {
    await pumpScreen(tester, _lesson(), error: Exception('offline'));
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.text(friendlyError(Exception('offline'))), findsOneWidget);
    expect(find.text('Registro da aula'), findsOneWidget);
  });
}
