import 'package:escola_musica/screens/slot_form_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _options = <List<Map<String, dynamic>>>[
  [
    {'id': 1, 'name': 'Ana'},
    {'id': 2, 'name': 'Beto'},
  ],
  [
    {'id': 1, 'name': 'Sala 1'},
  ],
];

Future<void> _pump(WidgetTester tester, SlotFormScreen screen) async {
  await tester.binding.setSurfaceSize(const Size(800, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(home: screen));
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Salvar'));
  await tester.tap(find.text('Salvar'));
  await tester.pumpAndSettle();
}

Map<String, dynamic> _slot({int duration = 60, List<String> students = const []}) => {
  'id': 5,
  'teacher_id': 1,
  'room_id': 1,
  'weekday': 2,
  'start_time': '14:00:00',
  'duration_min': duration,
  'kind': 'individual',
  'capacity': 1,
  'active': true,
  'enrollment_slots': [
    for (final (i, name) in students.indexed)
      {
        'enrollment_id': i,
        'enrollment': {
          'status': 'active',
          'student': {'name': name},
        },
      },
  ],
};

void main() {
  testWidgets('requires teacher, room, weekday and start time', (tester) async {
    await _pump(tester, SlotFormScreen(loadOptions: () async => _options));
    await _save(tester);
    expect(find.text('Obrigatório'), findsNWidgets(4));
  });

  testWidgets('a group needs at least 2 spots', (tester) async {
    await _pump(tester, SlotFormScreen(loadOptions: () async => _options));
    expect(find.widgetWithText(TextFormField, 'Vagas *'), findsNothing);

    await tester.tap(find.text('Grupo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Vagas *'), '1');
    await _save(tester);
    expect(find.text('Uma turma tem pelo menos 2 vagas'), findsOneWidget);
  });

  testWidgets('from the enrollment form the teacher is fixed', (tester) async {
    await _pump(tester, SlotFormScreen(teacherId: 2, loadOptions: () async => _options));
    final teacher = find.widgetWithText(DropdownButtonFormField<int>, 'Beto');
    expect(teacher, findsOneWidget);
    expect(tester.widget<DropdownButtonFormField<int>>(teacher).onChanged, isNull);
  });

  testWidgets('edits an existing group slot, with a start time at any minute', (tester) async {
    await _pump(
      tester,
      SlotFormScreen(
        slot: const {
          'id': 5,
          'teacher_id': 1,
          'room_id': 1,
          'weekday': 2,
          'start_time': '14:15:00',
          'kind': 'group',
          'capacity': 3,
          'active': true,
        },
        loadOptions: () async => _options,
      ),
    );
    expect(find.text('Editar horário'), findsOneWidget);
    expect(find.text('Terça'), findsOneWidget);
    expect(find.text('14:15'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '3'), findsOneWidget);
    expect(find.text('Horário ativo'), findsOneWidget);
  });

  testWidgets('a new slot from the agenda starts with its day, time and teacher, all editable', (tester) async {
    await _pump(
      tester,
      SlotFormScreen(
        initialTeacherId: 2,
        initialWeekday: 4,
        initialStartTime: '10:00',
        loadOptions: () async => _options,
      ),
    );
    expect(find.text('Novo horário'), findsOneWidget);
    final teacher = find.widgetWithText(DropdownButtonFormField<int>, 'Beto');
    expect(tester.widget<DropdownButtonFormField<int>>(teacher).onChanged, isNotNull);
    expect(find.text('Quinta'), findsOneWidget);
    expect(find.text('10:00'), findsOneWidget);
    expect(find.text('Horário ativo'), findsNothing);
  });

  testWidgets('shows the duration of the slot and offers the usual ones', (tester) async {
    await _pump(tester, SlotFormScreen(loadOptions: () async => _options));
    expect(find.text('60 min'), findsOneWidget);

    await tester.tap(find.text('60 min'));
    await tester.pumpAndSettle();
    for (final label in ['30 min', '45 min', '90 min', '120 min']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('keeps an unusual duration of an existing slot', (tester) async {
    await _pump(tester, SlotFormScreen(slot: _slot(duration: 50), loadOptions: () async => _options));
    expect(find.text('50 min'), findsOneWidget);
  });

  testWidgets('with students the teacher and the active switch are locked', (tester) async {
    await _pump(
      tester,
      SlotFormScreen(
        slot: _slot(students: ['Helena Martins']),
        loadOptions: () async => _options,
      ),
    );
    expect(find.text('Alunos neste horário: Helena Martins'), findsOneWidget);
    expect(find.text('Tire o aluno nas matrículas para trocar o professor.'), findsOneWidget);
    final teacher = find.widgetWithText(DropdownButtonFormField<int>, 'Ana');
    expect(tester.widget<DropdownButtonFormField<int>>(teacher).onChanged, isNull);
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged, isNull);
  });

  testWidgets('without students the teacher and the active switch are free', (tester) async {
    await _pump(tester, SlotFormScreen(slot: _slot(), loadOptions: () async => _options));
    expect(find.textContaining('Alunos neste horário'), findsNothing);
    final teacher = find.widgetWithText(DropdownButtonFormField<int>, 'Ana');
    expect(tester.widget<DropdownButtonFormField<int>>(teacher).onChanged, isNotNull);
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged, isNotNull);
    expect(find.text('Vale toda semana, a partir de hoje. Aulas passadas não mudam.'), findsOneWidget);
  });
}
