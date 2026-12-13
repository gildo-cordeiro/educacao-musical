import 'package:escola_musica/screens/accept_invite_screen.dart';
import 'package:escola_musica/screens/forgot_password_screen.dart';
import 'package:escola_musica/screens/login_screen.dart';
import 'package:escola_musica/utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpScreen(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
  }

  testWidgets('shows the login fields and buttons', (tester) async {
    await pumpScreen(tester);
    expect(find.widgetWithText(TextField, 'E-mail ou celular'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Senha'), findsOneWidget);
    expect(find.text('Entrar'), findsOneWidget);
    expect(find.text('Recebi um convite'), findsOneWidget);
    expect(find.text('Criar minha escola'), findsOneWidget);
    expect(find.text('Esqueci a senha'), findsOneWidget);
  });

  testWidgets('hides the password, and shows it on request', (tester) async {
    await pumpScreen(tester);
    TextField password() => tester.widget<TextField>(find.widgetWithText(TextField, 'Senha'));
    expect(password().obscureText, isTrue);
    await tester.tap(find.byTooltip('Mostrar senha'));
    await tester.pump();
    expect(password().obscureText, isFalse);
    await tester.tap(find.byTooltip('Ocultar senha'));
    await tester.pump();
    expect(password().obscureText, isTrue);
  });

  testWidgets('opens the forgot password screen with the login typed', (tester) async {
    await pumpScreen(tester);
    await tester.enterText(find.widgetWithText(TextField, 'E-mail ou celular'), 'dono@escola.com');
    await tester.tap(find.text('Esqueci a senha'));
    await tester.pumpAndSettle();
    expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    expect(find.widgetWithText(TextField, 'dono@escola.com'), findsOneWidget);
  });

  testWidgets('shows a generic error when signing in fails unexpectedly', (tester) async {
    await pumpScreen(tester);
    await tester.enterText(find.widgetWithText(TextField, 'E-mail ou celular'), 'dono@escola.com');
    await tester.enterText(find.widgetWithText(TextField, 'Senha'), '123456');
    // Supabase isn't initialized in tests, so the sign-in call throws an error that is neither auth nor network.
    await tester.tap(find.text('Entrar'));
    await tester.pump();
    expect(find.text(unknownErrorMessage), findsOneWidget);
  });

  testWidgets('opens the invite screen', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.text('Recebi um convite'));
    await tester.pumpAndSettle();
    expect(find.byType(AcceptInviteScreen), findsOneWidget);
  });
}
