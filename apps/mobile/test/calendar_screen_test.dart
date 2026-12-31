import 'package:escola_musica/api/calendar_api.dart';
import 'package:escola_musica/domain/access.dart';
import 'package:escola_musica/screens/calendar_screen.dart';
import 'package:escola_musica/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> _lesson(int id, String date, String time, int teacher, String student, {String status = 'scheduled'}) => {
  'id': id,
  'date': date,
  'start_time': time,
  'duration_min': 60,
  'status': status,
  'report': null,
  'room_id': 1,
  'room': {'name': teacher == 1 ? 'Sala 1' : 'Sala 2'},
  'teacher_id': teacher,
  'teacher': {'name': teacher == 1 ? 'Marcos Teixeira' : 'Paula Andrade'},
  'makeup_for': null,
  'moved_from_date': null,
  'moved_to_date': null,
  'attendance': [
    {'student_id': id, 'status': null, 'note': null, 'student': {'name': student}, 'makeup': null},
  ],
};

Map<String, dynamic> _slot(int id, int teacher, String time, {List<String> students = const []}) => {
  'id': id,
  'teacher_id': teacher,
  'room_id': 1,
  'weekday': 3,
  'start_time': time,
  'duration_min': 60,
  'kind': 'individual',
  'capacity': 1,
  'active': true,
  'teacher': {'name': teacher == 1 ? 'Marcos Teixeira' : 'Paula Andrade'},
  'room': {'name': teacher == 1 ? 'Sala 1' : 'Sala 2'},
  'enrollment_slots': [
    for (final s in students)
      {
        'enrollment_id': s.hashCode,
        'enrollment': {'status': 'active', 'student': {'name': s}, 'instrument': {'name': 'Violão'}},
      },
  ],
};

final _lessons = [
  _lesson(1, '2026-12-30', '16:00', 1, 'Helena Martins'),
  _lesson(2, '2026-12-30', '16:00', 2, 'Davi Oliveira'),
  _lesson(3, '2026-12-31', '10:00', 1, 'Laura Pereira'),
];

final _slots = [
  _slot(1, 1, '16:00:00', students: ['Helena Martins']),
  _slot(2, 2, '16:00:00', students: ['Davi Oliveira']),
  _slot(3, 2, '15:00:00'),
];

class _Calls {
  final loads = <({DateTime from, DateTime to})>[];
  final cancelled = <(int, bool)>[];
}

CalendarScreen _screen(
  _Calls calls, {
  Access access = const Access(isOwner: true),
  List<Map<String, dynamic>> holidays = const [],
  Future<CalendarData> Function(DateTime, DateTime)? load,
}) => CalendarScreen(
  access: access,
  today: DateTime(2026, 12, 30),
  now: DateTime(2026, 12, 30, 10),
  loadData: load ??
      (from, to) async {
        calls.loads.add((from: from, to: to));
        return (
          lessons: [
            for (final l in _lessons)
              if (!DateTime.parse(l['date']).isBefore(from) && !DateTime.parse(l['date']).isAfter(to)) l,
          ],
          holidays: holidays,
          slots: _slots,
          rooms: <Map<String, dynamic>>[
            {'id': 1, 'name': 'Sala 1'},
            {'id': 2, 'name': 'Sala 2'},
          ],
        );
      },
  setCancelled: (id, cancelled) async => calls.cancelled.add((id, cancelled)),
);

Future<void> _pump(WidgetTester tester, CalendarScreen screen) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: appTheme, home: screen));
  await tester.pumpAndSettle();
}

Future<void> _tapView(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(OutlinedButton, label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('opens on today as a day timeline with lessons and free slots', (tester) async {
    final calls = _Calls();
    await _pump(tester, _screen(calls));

    expect(find.text('Aulas e agenda'), findsOneWidget);
    expect(find.text('qua, 30 dez'), findsOneWidget);
    expect(find.text('Helena Martins'), findsOneWidget);
    expect(find.text('Davi Oliveira'), findsOneWidget);
    expect(find.text('Laura Pereira'), findsNothing);
    expect(find.text('Livre'), findsOneWidget);
    expect(find.byTooltip('Novo horário'), findsOneWidget);
    expect(find.text('Marcar feriado'), findsOneWidget);
    expect(calls.loads, [(from: DateTime(2026, 12, 30), to: DateTime(2026, 12, 30))]);
  });

  testWidgets('week, month and list views load their period and show the days', (tester) async {
    final calls = _Calls();
    await _pump(tester, _screen(calls));

    await _tapView(tester, 'Semana');
    expect(find.text('28 dez – 3 jan'), findsOneWidget);
    expect(find.text('Quarta · hoje'), findsOneWidget);
    expect(find.text('Helena Martins'), findsOneWidget);
    expect(find.text('Laura Pereira'), findsOneWidget);
    expect(calls.loads.last, (from: DateTime(2026, 12, 28), to: DateTime(2027, 1, 3)));

    await _tapView(tester, 'Mês');
    expect(find.text('dezembro 2026'), findsOneWidget);
    expect(find.text('Quarta-feira, 30 de dezembro'), findsOneWidget);
    expect(calls.loads.last, (from: DateTime(2026, 11, 30), to: DateTime(2027, 1, 3)));

    await _tapView(tester, 'Lista');
    expect(find.text('A registrar'), findsNWidgets(2));
    expect(find.text('Horário livre'), findsNothing);
  });

  testWidgets('moves between days and back to today', (tester) async {
    final calls = _Calls();
    await _pump(tester, _screen(calls));

    await tester.tap(find.byTooltip('Próximo período'));
    await tester.pumpAndSettle();
    expect(find.text('qui, 31 dez'), findsOneWidget);
    expect(find.text('Laura Pereira'), findsOneWidget);
    expect(calls.loads.last, (from: DateTime(2026, 12, 31), to: DateTime(2026, 12, 31)));

    await tester.tap(find.text('Hoje'));
    await tester.pumpAndSettle();
    expect(find.text('qua, 30 dez'), findsOneWidget);
    expect(find.text('Helena Martins'), findsOneWidget);
  });

  testWidgets('a lesson opens with what the owner can do and where it comes from', (tester) async {
    await _pump(tester, _screen(_Calls()));

    await tester.tap(find.text('Helena Martins'));
    await tester.pumpAndSettle();

    expect(find.text('Registrar aula'), findsOneWidget);
    expect(find.text('Mover só esta'), findsOneWidget);
    expect(find.text('Cancelar só esta'), findsOneWidget);
    expect(find.text('Faz parte do horário fixo'), findsOneWidget);
    expect(find.textContaining('Toda quarta · 16:00 às 17:00'), findsOneWidget);
    expect(find.text('Editar horário fixo'), findsOneWidget);
  });

  testWidgets('cancelling only this lesson saves and reloads', (tester) async {
    final calls = _Calls();
    await _pump(tester, _screen(calls));

    await tester.tap(find.text('Helena Martins'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar só esta'));
    await tester.pumpAndSettle();

    expect(calls.cancelled, [(1, true)]);
    expect(calls.loads, hasLength(2));
    expect(find.text('Registrar aula'), findsNothing);
  });

  testWidgets('a free slot opens as a free slot, editable by the owner', (tester) async {
    await _pump(tester, _screen(_Calls()));

    await tester.tap(find.text('Livre'));
    await tester.pumpAndSettle();

    expect(find.text('Horário livre'), findsOneWidget);
    expect(find.text('Toda quarta · 15:00 às 16:00'), findsOneWidget);
    expect(find.text('Editar horário'), findsOneWidget);
  });

  testWidgets('a teacher without permissions only looks', (tester) async {
    await _pump(tester, _screen(_Calls(), access: const Access(isOwner: false, teacherId: 1)));

    expect(find.text('Minha agenda'), findsOneWidget);
    expect(find.byTooltip('Novo horário'), findsNothing);
    expect(find.text('Marcar feriado'), findsNothing);

    await tester.tap(find.text('Helena Martins'));
    await tester.pumpAndSettle();
    expect(find.text('Registrar aula'), findsNothing);
    expect(find.text('Mover só esta'), findsNothing);
    expect(find.text('Cancelar só esta'), findsNothing);
    expect(find.text('Editar horário fixo'), findsNothing);
    expect(find.text('Faz parte do horário fixo'), findsOneWidget);
  });

  testWidgets('a teacher gets the buttons the owner allowed', (tester) async {
    final access = Access(
      isOwner: false,
      teacherId: 1,
      permissions: {'attendance_record', 'lessons_move_own', 'slots_manage'},
    );
    await _pump(tester, _screen(_Calls(), access: access));

    expect(find.byTooltip('Novo horário'), findsOneWidget);
    await tester.tap(find.text('Helena Martins'));
    await tester.pumpAndSettle();
    expect(find.text('Registrar aula'), findsOneWidget);
    expect(find.text('Mover só esta'), findsOneWidget);
    expect(find.text('Cancelar só esta'), findsNothing);
    expect(find.text('Editar horário fixo'), findsOneWidget);
  });

  testWidgets('filters hide a teacher\'s lessons', (tester) async {
    await _pump(tester, _screen(_Calls()));
    expect(find.byTooltip('Filtros'), findsOneWidget);

    await tester.tap(find.byTooltip('Filtros'));
    await tester.pumpAndSettle();
    expect(find.text('Paula Andrade'), findsOneWidget);
    await tester.tap(find.text('Paula Andrade'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pronto'));
    await tester.pumpAndSettle();

    expect(find.text('Davi Oliveira'), findsNothing);
    expect(find.text('Helena Martins'), findsOneWidget);
  });

  testWidgets('a holiday is shown and the free slots go away', (tester) async {
    final holidays = [
      {'date': '2026-12-30', 'name': 'Natal antecipado'},
    ];
    await _pump(tester, _screen(_Calls(), holidays: holidays));

    expect(find.text('Feriado: Natal antecipado'), findsOneWidget);
    expect(find.text('Desmarcar'), findsOneWidget);
    expect(find.text('Livre'), findsNothing);
  });

  testWidgets('a load failure offers to try again', (tester) async {
    var fail = true;
    await _pump(
      tester,
      _screen(
        _Calls(),
        load: (from, to) async {
          if (fail) throw Exception('boom');
          return (
            lessons: <Map<String, dynamic>>[],
            holidays: <Map<String, dynamic>>[],
            slots: <Map<String, dynamic>>[],
            rooms: <Map<String, dynamic>>[],
          );
        },
      ),
    );

    expect(find.text('Tentar de novo'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Tentar de novo'));
    await tester.pumpAndSettle();
    expect(find.text('Tentar de novo'), findsNothing);
    expect(find.text('qua, 30 dez'), findsOneWidget);
  });
}
