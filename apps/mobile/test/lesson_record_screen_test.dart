import 'package:escola_musica/screens/lesson_record_screen.dart';
import 'package:escola_musica/utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> _lesson({
  String date = '2026-12-07',
  String status = 'scheduled',
  String? report,
  String? caio,
  String? makeupFor,
}) => {
  'makeup_for': makeupFor == null ? null : {'date': makeupFor},
  'id': 7,
  'date': date,
  'start_time': '14:00:00',
  'duration_min': 60,
  'status': status,
  'report': report,
  'teacher': {'name': 'Ana'},
  'room': {'name': 'Sala 1'},
  'attendance': [
    {'student_id': 2, 'status': caio, 'note': null, 'student': {'name': 'Caio'}},
    {'student_id': 1, 'status': 'present', 'note': 'Chegou cedo', 'student': {'name': 'Bia'}},
  ],
};

void main() {
  final today = DateTime(2026, 12, 7, 15);

  Future<List<Object>> pumpScreen(WidgetTester tester, Map<String, dynamic> lesson,
      {bool holiday = false,
      bool showTeacher = false,
      bool canMakeup = true,
      Object? error,
      List<Map<String, dynamic>> makeups = const [],
      List<Object>? calls}) async {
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
        canMakeup: canMakeup,
        today: today,
        save: (id, report, attendance) async {
          if (error != null) throw error;
          saved.addAll([id, report, attendance]);
        },
        loadMakeups: (id, date) async {
          calls?.add('load $id');
          return makeups;
        },
        unscheduleMakeup: (id, student) async => calls?.add('unschedule $id $student'),
        openMakeupForm: (student, name, makeup) async {
          calls?.add('form $student $name ${makeup?['id']}');
          return true;
        },
      ),
    ));
    await tester.pumpAndSettle();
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

  Map<String, dynamic> makeup({String? mark}) => {
    'id': 9,
    'date': '2026-12-08',
    'start_time': '15:00:00',
    'duration_min': 60,
    'status': mark == null ? 'scheduled' : 'held',
    'report': null,
    'room': {'name': 'Sala 2'},
    'attendance': [
      {'student_id': 2, 'status': mark},
    ],
  };

  testWidgets('a saved absence with make-up offers to schedule it', (tester) async {
    final calls = <Object>[];
    await pumpScreen(tester, _lesson(caio: 'absent_makeup'), calls: calls);
    expect(find.text('Agendar reposição'), findsOneWidget, reason: 'only under Caio');
    await tester.tap(find.text('Agendar reposição'));
    await tester.pumpAndSettle();
    expect(calls, ['load 7', 'form 2 Caio null', 'load 7']);
  });

  testWidgets('shows a scheduled make-up, which can be moved or undone', (tester) async {
    final calls = <Object>[];
    await pumpScreen(tester, _lesson(caio: 'absent_makeup'), makeups: [makeup()], calls: calls);
    expect(find.text('Reposição agendada'), findsOneWidget);
    expect(find.text('Terça, 08/12/2026 · 15:00 às 16:00 · Sala 2'), findsOneWidget);
    await tester.tap(find.text('Remarcar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Desmarcar'));
    await tester.pumpAndSettle();
    expect(calls, ['load 7', 'form 2 Caio 9', 'load 7', 'unschedule 7 2', 'load 7']);
  });

  testWidgets('without the make-up permission there is no button to schedule one', (tester) async {
    await pumpScreen(tester, _lesson(caio: 'absent_makeup'), canMakeup: false);
    expect(find.text('Agendar reposição'), findsNothing);
  });

  testWidgets('without the make-up permission a scheduled one cannot be moved or undone', (tester) async {
    await pumpScreen(tester, _lesson(caio: 'absent_makeup'), makeups: [makeup()], canMakeup: false);
    expect(find.text('Reposição agendada'), findsOneWidget);
    expect(find.text('Remarcar'), findsNothing);
    expect(find.text('Desmarcar'), findsNothing);
  });

  testWidgets('a make-up already recorded cannot be moved', (tester) async {
    await pumpScreen(tester, _lesson(caio: 'absent_makeup'), makeups: [makeup(mark: 'present')]);
    expect(find.text('Reposição registrada'), findsOneWidget);
    expect(find.text('Remarcar'), findsNothing);
    expect(find.text('Desmarcar'), findsNothing);
  });

  testWidgets('an unsaved absence with make-up asks to save first', (tester) async {
    final calls = <Object>[];
    await pumpScreen(tester, _lesson(), calls: calls);
    await tester.tap(find.text('Falta com reposição').at(1));
    await tester.pump();
    expect(find.text('Salve a presença para agendar a reposição.'), findsOneWidget);
    expect(find.text('Agendar reposição'), findsNothing);
    expect(calls, isEmpty, reason: 'no make-ups to load without a saved absence');
  });

  testWidgets('a make-up lesson names the lesson it replaces', (tester) async {
    await pumpScreen(tester, _lesson(makeupFor: '2026-11-30'));
    expect(find.text('Reposição da aula de 30/11/2026'), findsOneWidget);
  });
}
