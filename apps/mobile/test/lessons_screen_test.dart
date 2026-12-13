import 'package:escola_musica/screens/lessons_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> _lesson(String time, String teacher, String room, List<String> students,
        {String status = 'scheduled', String? makeupFor}) =>
    {
      'makeup_for': makeupFor == null ? null : {'date': makeupFor},
      'id': time.hashCode,
      'date': '2026-12-07',
      'start_time': time,
      'duration_min': 60,
      'status': status,
      'teacher': {'name': teacher},
      'room': {'name': room},
      'attendance': [for (final s in students) {'status': null, 'student': {'name': s}}],
    };

void main() {
  final today = DateTime(2026, 12, 7);

  Future<List<DateTime>> pumpScreen(WidgetTester tester, {required bool isOwner, Map<String, dynamic>? holiday}) async {
    final loaded = <DateTime>[];
    await tester.pumpWidget(MaterialApp(
      home: LessonsScreen(
        isOwner: isOwner,
        today: today,
        loadDay: (day) async {
          loaded.add(day);
          return (
            lessons: [
              _lesson('14:00:00', 'Ana', 'Sala 1', ['Bia']),
              _lesson('18:00:00', 'Beto', 'Sala 2', ['Caio', 'Duda'], status: 'cancelled'),
              _lesson('19:00:00', 'Ana', 'Sala 3', ['Caio'], makeupFor: '2026-11-30'),
            ],
            holiday: holiday,
          );
        },
      ),
    ));
    await tester.pumpAndSettle();
    return loaded;
  }

  testWidgets('owner sees each lesson with time, room, teacher and students', (tester) async {
    await pumpScreen(tester, isOwner: true);
    expect(find.text('Hoje'), findsOneWidget);
    expect(find.text('7 de dezembro de 2026'), findsOneWidget);
    expect(find.text('14:00 às 15:00 · Sala 1'), findsOneWidget);
    expect(find.text('Ana\nBia'), findsOneWidget);
    expect(find.text('Beto\nCaio, Duda'), findsOneWidget);
    expect(find.text('Cancelada'), findsOneWidget);
    expect(find.text('Marcar feriado'), findsOneWidget);
    expect(find.byTooltip('Opções da aula'), findsNWidgets(3));
  });

  testWidgets('teacher sees no teacher name nor owner actions', (tester) async {
    await pumpScreen(tester, isOwner: false);
    expect(find.text('Minhas aulas'), findsOneWidget);
    expect(find.text('Bia'), findsOneWidget);
    expect(find.text('Reposição da aula de 30/11/2026\nCaio'), findsOneWidget);
    expect(find.text('Marcar feriado'), findsNothing);
    expect(find.byTooltip('Opções da aula'), findsNothing);
  });

  testWidgets('moves between days and back to today', (tester) async {
    final loaded = await pumpScreen(tester, isOwner: false);
    await tester.tap(find.byTooltip('Próximo dia'));
    await tester.pumpAndSettle();
    expect(find.text('Amanhã'), findsOneWidget);
    await tester.tap(find.byTooltip('Dia anterior'));
    await tester.tap(find.byTooltip('Dia anterior'));
    await tester.pumpAndSettle();
    expect(find.text('Ontem'), findsOneWidget);
    await tester.tap(find.text('Voltar para hoje'));
    await tester.pumpAndSettle();
    expect(loaded, [today, DateTime(2026, 12, 8), today, DateTime(2026, 12, 6), today]);
  });

  testWidgets('a holiday is shown and its lessons count as given', (tester) async {
    await pumpScreen(tester, isOwner: true, holiday: {'date': '2026-12-07', 'name': 'Natal antecipado'});
    expect(find.text('Feriado: Natal antecipado'), findsOneWidget);
    expect(find.text('Desmarcar'), findsOneWidget);
    expect(find.text('Feriado'), findsNWidgets(2));
    expect(find.text('Cancelada'), findsOneWidget);
  });

  testWidgets('tapping a lesson opens its attendance and report', (tester) async {
    await pumpScreen(tester, isOwner: false);
    await tester.tap(find.text('14:00 às 15:00 · Sala 1'));
    await tester.pumpAndSettle();
    expect(find.text('Registro da aula'), findsOneWidget);
    expect(find.text('Relatório da aula'), findsOneWidget);
  });
}
