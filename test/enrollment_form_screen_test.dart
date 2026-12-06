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
  ],
  [
    {'id': 1, 'name': 'Start', 'classes_per_week': 1, 'drums_price': 70, 'standard_price': 60},
  ],
];

Future<void> _pumpForm(WidgetTester tester) async {
  // Tall enough that the whole form is built, so every field's error is findable.
  await tester.binding.setSurfaceSize(const Size(800, 2000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(
    home: EnrollmentFormScreen(loadOptions: () async => _options),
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
    expect(find.text('Ana'), findsOneWidget);

    await _select(tester, 'Instrumento *', 'Violão');
    expect(find.text('Ana'), findsNothing);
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
}
