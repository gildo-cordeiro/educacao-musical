import 'package:escola_musica/screens/enrollment_form_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _options = <List<Map<String, dynamic>>>[
  [
    {'id': 1, 'name': 'João'},
  ],
  [
    {'id': 1, 'name': 'Bateria', 'price_tier': 'drums'},
    {'id': 2, 'name': 'Violão', 'price_tier': 'standard'},
  ],
  [
    {
      'id': 1,
      'name': 'Ana',
      'teacher_instruments': [
        {'instrument_id': 1},
      ],
    },
    {
      'id': 2,
      'name': 'Beto',
      'teacher_instruments': [
        {'instrument_id': 1},
      ],
    },
  ],
  [
    {'id': 1, 'name': 'Start', 'classes_per_week': 1, 'drums_price': 70, 'standard_price': 60},
    {'id': 2, 'name': 'Comfort', 'classes_per_week': 2, 'drums_price': 140, 'standard_price': 120},
  ],
  [
    _slot(10, teacherId: 1, weekday: 1, time: '14:00:00'),
    _slot(11, teacherId: 1, weekday: 3, time: '14:00:00', links: [_link(99)]),
    _slot(12, teacherId: 2, weekday: 2, time: '09:00:00'),
  ],
];

Map<String, dynamic> _slot(int id,
        {required int teacherId, required int weekday, required String time, List links = const []}) =>
    {
      'id': id,
      'teacher_id': teacherId,
      'room_id': 1,
      'weekday': weekday,
      'start_time': time,
      'kind': 'individual',
      'capacity': 1,
      'active': true,
      'room': {'name': 'Sala 1'},
      'enrollment_slots': links,
    };

Map<String, dynamic> _link(int enrollmentId) => {
      'enrollment_id': enrollmentId,
      'enrollment': {'status': 'active', 'student': {'name': 'Outro'}},
    };

Future<void> _pumpForm(WidgetTester tester, {Map<String, dynamic>? enrollment}) async {
  // Tall enough that the whole form is built, so every field's error is findable.
  await tester.binding.setSurfaceSize(const Size(800, 2000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(
    home: EnrollmentFormScreen(enrollment: enrollment, loadOptions: () async => _options),
  ));
  await tester.pumpAndSettle();
}

Future<void> _select(WidgetTester tester, String label, String option) async {
  await tester.tap(find.widgetWithText(DropdownButtonFormField<int>, label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

Finder _feeField() => find.widgetWithText(TextFormField, 'Mensalidade *');

String _feeText(WidgetTester tester) => tester.widget<TextFormField>(_feeField()).controller!.text;

void main() {
  testWidgets('shows required-field errors', (tester) async {
    await _pumpForm(tester);
    await tester.ensureVisible(find.text('Salvar'));
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.text('Obrigatório'), findsNWidgets(4));
    expect(find.text('Informe um valor maior que zero'), findsOneWidget);
  });

  testWidgets('rejects a zero fee', (tester) async {
    await _pumpForm(tester);
    await tester.enterText(_feeField(), '0');
    await tester.ensureVisible(find.text('Salvar'));
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.text('Informe um valor maior que zero'), findsOneWidget);
  });

  testWidgets('suggests the drums price, then the standard price', (tester) async {
    await _pumpForm(tester);
    await _select(tester, 'Instrumento *', 'Bateria');
    await _select(tester, 'Plano *', 'Start (1x por semana)');
    expect(_feeText(tester), '70,00');

    await _select(tester, 'Instrumento *', 'Violão');
    expect(_feeText(tester), '60,00');
  });

  testWidgets('clears a teacher who does not teach the new instrument', (tester) async {
    await _pumpForm(tester);
    await _select(tester, 'Instrumento *', 'Bateria');
    await _select(tester, 'Professor *', 'Ana');
    expect(find.widgetWithText(DropdownButtonFormField<int>, 'Ana'), findsOneWidget);

    await _select(tester, 'Instrumento *', 'Violão');
    expect(find.widgetWithText(DropdownButtonFormField<int>, 'Ana'), findsNothing);
    expect(find.text('Nenhum professor dá esse instrumento. Ajuste em Professores.'), findsOneWidget);
  });

  testWidgets('a prefill from a converted lead selects student, instrument and teacher', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: EnrollmentFormScreen(
        prefill: const {'student_id': 1, 'instrument_id': 1, 'teacher_id': 1},
        loadOptions: () async => _options,
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Nova matrícula'), findsOneWidget);
    expect(find.widgetWithText(DropdownButtonFormField<int>, 'João'), findsOneWidget);
    expect(find.widgetWithText(DropdownButtonFormField<int>, 'Bateria'), findsOneWidget);
    expect(find.widgetWithText(DropdownButtonFormField<int>, 'Ana'), findsOneWidget);
  });

  testWidgets('offers only free slots of the chosen teacher and checks how many the plan needs', (tester) async {
    await _pumpForm(tester);
    await _select(tester, 'Instrumento *', 'Bateria');
    await _select(tester, 'Professor *', 'Ana');
    await _select(tester, 'Plano *', 'Comfort (2x por semana)');

    await tester.tap(find.text('Escolher horário'));
    await tester.pumpAndSettle();
    expect(find.text('Segunda 14:00'), findsOneWidget);
    expect(find.text('Quarta 14:00'), findsNothing, reason: 'full');
    expect(find.text('Terça 09:00'), findsNothing, reason: 'another teacher');
    await tester.tap(find.text('Segunda 14:00'));
    await tester.pumpAndSettle();
    expect(find.text('1 de 2 por semana'), findsOneWidget);

    await tester.enterText(_feeField(), '140');
    await tester.ensureVisible(find.text('Salvar'));
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.text('Escolha 2 horários'), findsOneWidget);
  });

  testWidgets('editing shows the enrollment slots, counting its own spot as free', (tester) async {
    await _pumpForm(tester, enrollment: {
      'id': 99,
      'student_id': 1,
      'instrument_id': 1,
      'teacher_id': 1,
      'plan_id': 1,
      'monthly_fee': 70,
      'start_date': '2026-12-01',
      'due_day': 1,
      'status': 'active',
      'enrollment_slots': [
        {'slot_id': 11},
      ],
    });
    expect(find.text('Quarta 14:00'), findsOneWidget);
    expect(find.text('1 de 1 por semana'), findsOneWidget);

    await _select(tester, 'Professor *', 'Beto');
    expect(find.text('Quarta 14:00'), findsNothing, reason: 'slots of the previous teacher are dropped');
  });

  Map<String, dynamic> editing(num fee) => {
        'id': 99,
        'student_id': 1,
        'instrument_id': 1,
        'teacher_id': 1,
        'plan_id': 1,
        'monthly_fee': fee,
        'start_date': '2026-12-01',
        'due_day': 1,
        'status': 'active',
        'enrollment_slots': [
          {'slot_id': 11},
        ],
      };

  testWidgets('editing warns when the fee differs from today\'s plan price and uses it on request', (tester) async {
    await _pumpForm(tester, enrollment: editing(60));
    expect(find.textContaining('Hoje o plano Start custa'), findsOneWidget);
    expect(find.textContaining('Esta matrícula está com'), findsOneWidget);

    await tester.ensureVisible(find.textContaining('Usar'));
    await tester.tap(find.textContaining('Usar'));
    await tester.pumpAndSettle();
    expect(_feeText(tester), '70,00');
    expect(find.textContaining('Hoje o plano Start custa'), findsNothing);
  });

  testWidgets('editing shows no warning when the fee matches the plan, nor on a new enrollment', (tester) async {
    await _pumpForm(tester, enrollment: editing(70));
    expect(find.textContaining('Hoje o plano'), findsNothing);

    await _pumpForm(tester);
    await _select(tester, 'Instrumento *', 'Bateria');
    await _select(tester, 'Plano *', 'Start (1x por semana)');
    await tester.enterText(_feeField(), '50');
    await tester.pumpAndSettle();
    expect(find.textContaining('Hoje o plano'), findsNothing);
  });
}
