import 'package:escola_musica/screens/forgot_password_screen.dart';
import 'package:escola_musica/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpScreen(WidgetTester tester, String login) async {
    await tester.pumpWidget(MaterialApp(theme: appTheme, home: ForgotPasswordScreen(login: login)));
  }

  testWidgets('an e-mail login is sent to the web app, where the link works', (tester) async {
    await pumpScreen(tester, 'dono@escola.com');
    expect(find.text(emailResetOnWebHelp), findsOneWidget);
    expect(find.text(phoneResetHelp), findsNothing);
  });

  testWidgets('a phone login is told to ask the administrator for a code', (tester) async {
    await pumpScreen(tester, '(84) 99999-0000');
    expect(find.text(phoneResetHelp), findsOneWidget);
    expect(find.text(emailResetOnWebHelp), findsNothing);
  });

  testWidgets('the help follows what is typed', (tester) async {
    await pumpScreen(tester, '');
    await tester.enterText(find.widgetWithText(TextField, 'E-mail ou celular'), '84 99999-0000');
    await tester.pump();
    expect(find.text(phoneResetHelp), findsOneWidget);
  });
}
