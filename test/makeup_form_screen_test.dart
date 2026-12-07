import 'package:escola_musica/screens/makeup_form_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _lesson = {'id': 7, 'date': '2026-12-07', 'room_id': 1};
final _rooms = [
  {'id': 1, 'name': 'Sala 1'},
  {'id': 2, 'name': 'Sala 2'},
];

void main() {
  Future<List<Object>> pumpScreen(WidgetTester tester, {Map<String, dynamic>? makeup, Object? error}) async {
    final saved = <Object>[];
    await tester.pumpWidget(MaterialApp(
      home: MakeupFormScreen(
        lesson: _lesson,
        studentId: 2,
        studentName: 'Caio',
        makeup: makeup,
        today: DateTime(2026, 12, 7),
        loadRooms: () async => _rooms,
        save: (lesson, student, date, start, room) async {
          if (error != null) throw error;
          saved.addAll([lesson, student, date, start, room]);
        },
      ),
    ));
    await tester.pumpAndSettle();
    return saved;
  }

  testWidgets('asks for date and time, with the missed lesson\'s room already chosen', (tester) async {
    final saved = await pumpScreen(tester);
    expect(find.text('Agendar reposição'), findsOneWidget);
    expect(find.text('Caio'), findsOneWidget);
    expect(find.text('Falta em 7 de dezembro de 2026'), findsOneWidget);
    expect(find.text('Sala 1'), findsOneWidget);
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.text('Obrigatório'), findsNWidgets(2));
    expect(saved, isEmpty);
  });

  testWidgets('moving a make-up starts from its date, time and room', (tester) async {
    final saved = await pumpScreen(tester,
        makeup: {'id': 9, 'date': '2026-12-08', 'start_time': '15:30:00', 'room_id': 2});
    expect(find.text('Remarcar reposição'), findsOneWidget);
    expect(find.text('Terça, 08/12/2026'), findsOneWidget);
    expect(find.text('15:30'), findsOneWidget);
    expect(find.text('Sala 2'), findsOneWidget);
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(saved, [7, 2, '2026-12-08', '15:30', 2]);
  });

  testWidgets('picks the date in the calendar', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.text('Data *'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Quinta, 10/12/2026'), findsOneWidget);
  });

  testWidgets('shows the database\'s reason when the time is taken', (tester) async {
    await pumpScreen(tester,
        makeup: {'id': 9, 'date': '2026-12-08', 'start_time': '15:30:00', 'room_id': 2}, error: Exception('offline'));
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.text('Não foi possível salvar. Verifique a internet e tente de novo.'), findsOneWidget);
    expect(find.text('Remarcar reposição'), findsOneWidget);
  });
}
