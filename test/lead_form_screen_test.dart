import 'package:escola_musica/screens/lead_form_screen.dart';
import 'package:escola_musica/screens/student_form_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const instruments = [
  {'id': 1, 'name': 'Bateria'},
  {'id': 2, 'name': 'Violão'},
];
const teachers = [
  {'id': 10, 'name': 'Ana', 'active': true, 'teacher_instruments': [{'instrument_id': 1}]},
  {'id': 11, 'name': 'Beto', 'active': true, 'teacher_instruments': [{'instrument_id': 2}]},
  {'id': 12, 'name': 'Caio', 'active': false, 'teacher_instruments': [{'instrument_id': 2}]},
];

void main() {
  Future<void> pumpForm(WidgetTester tester, [Map<String, dynamic>? lead]) async {
    await tester.pumpWidget(MaterialApp(
      home: LeadFormScreen(lead: lead, instruments: instruments, teachers: teachers),
    ));
  }

  Map<String, dynamic> savedLead(String status) => {
        'id': 1,
        'name': 'Duda',
        'phone': '84999990000',
        'instrument_id': 2,
        'teacher_id': 11,
        'trial_class_at': DateTime(2027, 3, 12, 14, 30).toUtc().toIso8601String(),
        'status': status,
      };

  testWidgets('requires a name and the trial date', (tester) async {
    await pumpForm(tester);
    await tester.tap(find.text('Salvar'));
    await tester.pump();
    expect(find.text('Informe o nome'), findsOneWidget);
    expect(find.text('Escolha o dia e a hora da aula'), findsOneWidget);
  });

  testWidgets('offers only active teachers of the chosen instrument', (tester) async {
    await pumpForm(tester);
    await tester.tap(find.widgetWithText(DropdownButtonFormField<int>, 'Instrumento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Violão').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(DropdownButtonFormField<int>, 'Professor'));
    await tester.pumpAndSettle();
    expect(find.text('Beto'), findsWidgets);
    expect(find.text('Ana'), findsNothing);
    expect(find.text('Caio'), findsNothing);
  });

  testWidgets('a saved lead shows its data, result and the convert button', (tester) async {
    await pumpForm(tester, savedLead('attended'));
    expect(find.text('Duda'), findsOneWidget);
    expect(find.text('12/03/2027 às 14:30'), findsOneWidget);
    expect(find.text('Compareceu'), findsOneWidget);
    expect(find.text('Converter em aluno'), findsOneWidget);
  });

  testWidgets('an enrolled lead cannot be converted again', (tester) async {
    await pumpForm(tester, savedLead('enrolled'));
    expect(find.text('Matriculado'), findsOneWidget);
    expect(find.text('Converter em aluno'), findsNothing);
  });

  testWidgets('converting opens the student form pre-filled', (tester) async {
    await pumpForm(tester, savedLead('attended'));
    await tester.ensureVisible(find.text('Converter em aluno'));
    await tester.tap(find.text('Converter em aluno'));
    await tester.pumpAndSettle();
    expect(find.byType(StudentFormScreen), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Duda'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '(84) 99999-0000'), findsOneWidget);
  });
}
