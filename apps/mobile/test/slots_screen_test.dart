import 'package:escola_musica/screens/slots_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> _slot(
  int id,
  int weekday,
  String time, {
  String kind = 'individual',
  int capacity = 1,
  bool active = true,
  List links = const [],
}) => {
  'id': id,
  'teacher_id': 1,
  'room_id': 1,
  'weekday': weekday,
  'start_time': time,
  'kind': kind,
  'capacity': capacity,
  'active': active,
  'teacher': {'name': 'Ana'},
  'room': {'name': 'Sala 1'},
  'enrollment_slots': links,
};

Map<String, dynamic> _link(int id, String student) => {
  'enrollment_id': id,
  'enrollment': {
    'status': 'active',
    'student': {'name': student},
  },
};

void main() {
  testWidgets('lists active slots from Monday on, with their students and spots', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SlotsScreen(
          loadSlots: () async => [
            _slot(1, 3, '14:00:00', links: [_link(1, 'João')]),
            _slot(2, 1, '18:00:00', kind: 'group', capacity: 4, links: [_link(2, 'Bia'), _link(3, 'Caio')]),
            _slot(3, 2, '10:00:00', active: false),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    final titles = tester.widgetList<ListTile>(find.byType(ListTile)).map((t) => (t.title as Text).data).toList();
    expect(titles, ['Segunda 18:00 · Sala 1', 'Quarta 14:00 · Sala 1']);
    expect(find.text('Ana · Grupo · 2 de 4 vagas\nBia, Caio'), findsOneWidget);
    expect(find.text('Cheio'), findsOneWidget);

    await tester.tap(find.text('Mostrar desativados'));
    await tester.pumpAndSettle();
    expect(find.text('Desativado'), findsOneWidget);
  });
}
