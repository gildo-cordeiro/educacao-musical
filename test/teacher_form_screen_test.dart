import 'package:escola_musica/screens/teacher_form_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpForm(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: TeacherFormScreen(instruments: [
        {'id': 1, 'name': 'Bateria'},
      ]),
    ));
  }

  testWidgets('requires a name', (tester) async {
    await pumpForm(tester);
    await tester.tap(find.text('Salvar'));
    await tester.pump();
    expect(find.text('Informe o nome'), findsOneWidget);
  });

  testWidgets('payout must be between 0 and 100', (tester) async {
    await pumpForm(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Repasse'), '150');
    await tester.tap(find.text('Salvar'));
    await tester.pump();
    expect(find.text('Informe um valor entre 0 e 100'), findsOneWidget);
  });

  testWidgets('starts with 50% payout and lists instruments', (tester) async {
    await pumpForm(tester);
    expect(find.widgetWithText(TextFormField, '50'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'Bateria'), findsOneWidget);
  });
}
