import 'package:escola_musica/api/api_client.dart';
import 'package:escola_musica/screens/move_lesson_screen.dart';
import 'package:escola_musica/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _lesson = <String, dynamic>{
  'id': 7,
  'date': '2026-12-30',
  'start_time': '16:00',
  'duration_min': 60,
  'room_id': 1,
  'teacher': {'name': 'Marcos Teixeira'},
  'attendance': [
    {'student_id': 1, 'status': null, 'student': {'name': 'Helena Martins'}},
  ],
};

final _rooms = <Map<String, dynamic>>[
  {'id': 1, 'name': 'Sala 1'},
  {'id': 2, 'name': 'Sala 2'},
];

Future<void> _open(WidgetTester tester, MoveLesson move) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: appTheme,
    home: Builder(
      builder: (context) => TextButton(
        onPressed: () => Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => MoveLessonScreen(lesson: _lesson, rooms: _rooms, move: move, today: DateTime(2026, 12, 30)),
          ),
        ),
        child: const Text('abrir'),
      ),
    ),
  ));
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the lesson and keeps the button off until something changes', (tester) async {
    await _open(tester, (id, date, time, room) async {});

    expect(find.text('Helena Martins'), findsOneWidget);
    expect(find.text('Quarta-feira, 30 de dezembro · 16:00 às 17:00'), findsOneWidget);
    expect(find.textContaining('Só esta aula muda'), findsOneWidget);
    final button = find.ancestor(of: find.text('Mover aula'), matching: find.byWidgetPredicate((w) => w is FilledButton));
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
  });

  testWidgets('moving to another room saves the lesson and closes', (tester) async {
    final calls = <(int, String, String, int)>[];
    await _open(tester, (id, date, time, room) async => calls.add((id, date, time, room)));

    await tester.tap(find.text('Sala 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sala 2').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mover aula'));
    await tester.pumpAndSettle();

    expect(calls, [(7, '2026-12-30', '16:00', 2)]);
    expect(find.text('Mover só esta aula'), findsNothing);
  });

  testWidgets('a refusal from the API is shown and the screen stays open', (tester) async {
    await _open(tester, (id, date, time, room) async {
      throw const ApiException(409, message: 'Marcos Teixeira já tem aula nesse horário.');
    });

    await tester.tap(find.text('Sala 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sala 2').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mover aula'));
    await tester.pumpAndSettle();

    expect(find.text('Marcos Teixeira já tem aula nesse horário.'), findsOneWidget);
    expect(find.text('Mover só esta aula'), findsOneWidget);
  });
}
