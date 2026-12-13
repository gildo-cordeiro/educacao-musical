import 'package:escola_musica/screens/agenda_screen.dart';
import 'package:escola_musica/screens/slot_form_screen.dart';
import 'package:escola_musica/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> _slot(
  int id,
  int teacher,
  int room,
  int weekday,
  String time, {
  String kind = 'individual',
  int capacity = 1,
  List links = const [],
}) => {
  'id': id,
  'teacher_id': teacher,
  'room_id': room,
  'weekday': weekday,
  'start_time': time,
  'duration_min': 60,
  'kind': kind,
  'capacity': capacity,
  'active': true,
  'teacher': {'name': teacher == 1 ? 'Ana' : 'Beto'},
  'room': {'name': 'Sala $room'},
  'enrollment_slots': links,
};

Map<String, dynamic> _link(int id, String student, String instrument) => {
  'enrollment_id': id,
  'enrollment': {
    'status': 'active',
    'student': {'name': student},
    'instrument': {'name': instrument},
  },
};

final _slots = [
  _slot(1, 1, 1, 1, '14:30:00', links: [_link(1, 'João', 'Violão')]),
  _slot(
    2,
    2,
    1,
    3,
    '18:00:00',
    kind: 'group',
    capacity: 4,
    links: [_link(2, 'Bia', 'Canto'), _link(3, 'Caio', 'Canto')],
  ),
  _slot(3, 1, 2, 5, '09:00:00'),
];

final _teachers = [
  {'id': 1, 'name': 'Ana'},
  {'id': 2, 'name': 'Beto'},
];

final _rooms = [
  {'id': 1, 'name': 'Sala 1'},
  {'id': 2, 'name': 'Sala 2'},
];

Future<void> _pump(WidgetTester tester, AgendaScreen screen, {Size size = const Size(400, 900)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: appTheme, home: screen));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the owner sees the first teacher\'s week, with instrument, students and room', (tester) async {
    await _pump(tester, AgendaScreen(isOwner: true, loadData: () async => [_slots, _teachers, _rooms]));
    expect(tester.takeException(), isNull);
    for (final day in ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb']) {
      expect(find.text(day), findsOneWidget);
    }
    expect(find.text('Dom'), findsNothing);
    expect(find.text('14:30'), findsOneWidget);
    expect(find.text('Violão'), findsOneWidget);
    expect(find.text('João'), findsOneWidget);
    expect(find.text('Sala 1'), findsOneWidget);
    expect(find.text('09:00'), findsWidgets);
    expect(find.text('Livre'), findsNWidgets(2), reason: 'the legend and the free slot');
    expect(find.text('Canto'), findsNothing, reason: "Beto's slot is not shown");
  });

  testWidgets('filters by room, naming the teacher of each slot', (tester) async {
    await _pump(tester, AgendaScreen(isOwner: true, loadData: () async => [_slots, _teachers, _rooms]));
    await tester.tap(find.text('Sala'));
    await tester.pumpAndSettle();

    expect(find.text('Violão'), findsOneWidget);
    expect(find.text('Canto'), findsOneWidget);
    expect(find.text('18:00 · 2/4'), findsOneWidget);
    expect(find.text('Bia, Caio'), findsOneWidget);
    expect(find.text('Beto'), findsOneWidget);
    expect(find.text('Livre'), findsOneWidget, reason: 'only the legend, the free slot is in room 2');
  });

  testWidgets('tapping a slot shows its details, with an edit button for the owner', (tester) async {
    await _pump(tester, AgendaScreen(isOwner: true, loadData: () async => [_slots, _teachers, _rooms]));
    await tester.tap(find.text('João'));
    await tester.pumpAndSettle();
    expect(find.text('Segunda 14:30'), findsOneWidget);
    expect(find.text('Ana · Sala 1'), findsOneWidget);
    expect(find.text('Individual'), findsNWidgets(2), reason: 'the legend and the details');
    expect(find.text('Editar horário'), findsOneWidget);
  });

  testWidgets('tapping a free hour starts a new slot for that day, hour and teacher', (tester) async {
    await _pump(
      tester,
      AgendaScreen(
        isOwner: true,
        loadData: () async => [_slots, _teachers, _rooms],
        loadSlotFormOptions: () async => [_teachers, _rooms],
      ),
    );
    // The grid starts at 8h with 84 px per hour: tap Tuesday at 10h.
    final tuesday = tester.getCenter(find.text('Ter'));
    final top = tester.getBottomLeft(find.text('Ter')).dy;
    await tester.tapAt(Offset(tuesday.dx, top + 2 * 84 + 40));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final form = tester.widget<SlotFormScreen>(find.byType(SlotFormScreen));
    expect(form.slot, isNull);
    expect(form.initialWeekday, 2);
    expect(form.initialStartTime, '10:00');
    expect(form.initialTeacherId, 1);
    expect(form.initialRoomId, isNull);
  });

  testWidgets('a teacher sees their week without filters or editing', (tester) async {
    final mine = _slots.where((s) => s['teacher_id'] == 1).toList();
    await _pump(tester, AgendaScreen(isOwner: false, loadData: () async => [mine, const [], const []]));
    expect(find.text('Minha agenda'), findsOneWidget);
    expect(find.text('Professor'), findsNothing);
    expect(find.text('Violão'), findsOneWidget);

    await tester.tap(find.text('João'));
    await tester.pumpAndSettle();
    expect(find.text('Ana · Sala 1'), findsOneWidget);
    expect(find.text('Editar horário'), findsNothing);
  });

  testWidgets('a teacher without slots is told so', (tester) async {
    await _pump(tester, AgendaScreen(isOwner: false, loadData: () async => [const [], const [], const []]));
    expect(find.text('Você ainda não tem horários.'), findsOneWidget);
  });

  testWidgets('fits a 360 dp phone with large text, scrolling sideways', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(
      tester,
      AgendaScreen(isOwner: true, loadData: () async => [_slots, _teachers, _rooms]),
      size: const Size(360, 800),
    );
    expect(tester.takeException(), isNull);
  });
}
