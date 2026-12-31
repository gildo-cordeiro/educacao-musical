import 'package:escola_musica/screens/plan_form_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpForm(WidgetTester tester, [Map<String, dynamic>? plan]) async {
    await tester.pumpWidget(MaterialApp(home: PlanFormScreen(plan: plan)));
  }

  testWidgets('shows saved prices in Brazilian format', (tester) async {
    await pumpForm(tester, {
      'id': 1, 'name': 'Start', 'classes_per_week': 1, 'drums_price': 70, 'standard_price': 60.5,
    });
    expect(find.text('Editar plano'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '70,00'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '60,50'), findsOneWidget);
  });

  testWidgets('tells that a new price lets the user choose which students to readjust', (tester) async {
    await pumpForm(tester);
    expect(find.text('Ao salvar um preço novo, você escolhe quais alunos reajustar e a partir de qual mês.'),
        findsOneWidget);
  });

  testWidgets('requires name and prices above zero', (tester) async {
    await pumpForm(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Mensalidade para bateria *'), '0');
    await tester.tap(find.text('Salvar'));
    await tester.pump();
    expect(find.text('Informe o nome'), findsOneWidget);
    expect(find.text('Informe um valor maior que zero'), findsNWidgets(2));
  });

  testWidgets('classes per week must be between 1 and 7', (tester) async {
    await pumpForm(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Aulas por semana *'), '8');
    await tester.tap(find.text('Salvar'));
    await tester.pump();
    expect(find.text('Informe um número de 1 a 7'), findsOneWidget);
  });

  testWidgets('formats prices from the cents as they are typed', (tester) async {
    await pumpForm(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Mensalidade para bateria *'), '150000');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Mensalidade para os demais instrumentos *'), '7055');
    await tester.pump();
    expect(find.widgetWithText(TextFormField, '1.500,00'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '70,55'), findsOneWidget);
  });
}
