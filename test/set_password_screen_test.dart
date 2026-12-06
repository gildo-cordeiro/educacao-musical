import 'package:escola_musica/screens/set_password_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpScreen(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: SetPasswordScreen(email: 'ana@escola.com')));
  }

  testWidgets('shows the e-mail the teacher will log in with', (tester) async {
    await pumpScreen(tester);
    expect(find.textContaining('ana@escola.com'), findsOneWidget);
  });

  testWidgets('requires at least 6 characters', (tester) async {
    await pumpScreen(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Senha'), '123');
    await tester.tap(find.text('Salvar senha'));
    await tester.pump();
    expect(find.text('Use pelo menos 6 caracteres'), findsOneWidget);
  });

  testWidgets('requires both passwords to match', (tester) async {
    await pumpScreen(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Senha'), '123456');
    await tester.enterText(find.widgetWithText(TextFormField, 'Repita a senha'), '654321');
    await tester.tap(find.text('Salvar senha'));
    await tester.pump();
    expect(find.text('As senhas não são iguais'), findsOneWidget);
  });
}
