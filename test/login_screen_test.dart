import 'package:escola_musica/screens/accept_invite_screen.dart';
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
  });

  testWidgets('hides the password', (tester) async {
    await pumpScreen(tester);
    final password = tester.widget<TextField>(find.widgetWithText(TextField, 'Senha'));
    expect(password.obscureText, isTrue);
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
