import 'package:escola_musica/screens/lessons_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> _lesson(String time, String room, List<String> students,
        {String status = 'scheduled', String? makeupFor}) =>
    {
      'makeup_for': makeupFor == null ? null : {'date': makeupFor},
      'id': time.hashCode,
      'date': '2026-12-07',
      'start_time': time,
      'duration_min': 60,
      'status': status,
      'teacher': {'name': 'Ana'},
      'room': {'name': room},
      'attendance': [for (final s in students) {'status': null, 'student': {'name': s}}],
    };

void main() {
  Future<void> pumpToday(WidgetTester tester, {Map<String, dynamic>? holiday}) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: TodayLessons(
            loadDay: (day) async => (
              lessons: [
                _lesson('14:00:00', 'Sala 1', ['Bia']),
                _lesson('18:00:00', 'Sala 2', ['Caio', 'Duda'], status: 'cancelled'),
                _lesson('19:00:00', 'Sala 3', ['Caio'], makeupFor: '2026-11-30'),
              ],
              holiday: holiday,
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('lists each lesson with time, room and students', (tester) async {
    await pumpToday(tester);
    expect(find.text('Aulas de hoje'), findsOneWidget);
    expect(find.text('14:00 às 15:00 · Sala 1'), findsOneWidget);
    expect(find.text('Bia'), findsOneWidget);
    expect(find.text('Caio, Duda'), findsOneWidget);
    expect(find.text('Cancelada'), findsOneWidget);
    expect(find.text('Reposição da aula de 30/11/2026\nCaio'), findsOneWidget);
  });

  testWidgets('a holiday is shown and its lessons count as given', (tester) async {
    await pumpToday(tester, holiday: {'date': '2026-12-07', 'name': 'Natal antecipado'});
    expect(find.text('Feriado: Natal antecipado'), findsOneWidget);
    expect(find.text('Desmarcar'), findsNothing);
    expect(find.text('Feriado'), findsNWidgets(2));
    expect(find.text('Cancelada'), findsOneWidget);
  });

  testWidgets('tapping a lesson opens its attendance and report', (tester) async {
    await pumpToday(tester);
    await tester.tap(find.text('14:00 às 15:00 · Sala 1'));
    await tester.pumpAndSettle();
    expect(find.text('Registro da aula'), findsOneWidget);
    expect(find.text('Relatório da aula'), findsOneWidget);
  });
}
