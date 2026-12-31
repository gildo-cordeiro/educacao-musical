import 'package:escola_musica/screens/forgot_password_screen.dart';
import 'package:escola_musica/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpScreen(WidgetTester tester, String login, Future<void> Function(String) send) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: ForgotPasswordScreen(login: login, send: send),
      ),
    );
  }

  testWidgets('sends the link for an e-mail and gives the same answer for any login', (tester) async {
    String? sent;
    await pumpScreen(tester, 'dono@escola.com', (login) async => sent = login);
    await tester.tap(find.text('Enviar link'));
    await tester.pumpAndSettle();
    expect(sent, 'dono@escola.com');
    expect(find.text('Confira o seu e-mail'), findsOneWidget);
    expect(find.text(resetSentMessage), findsOneWidget);
  });

  testWidgets('accepts a phone login', (tester) async {
    String? sent;
    await pumpScreen(tester, '(84) 99999-0000', (login) async => sent = login);
    await tester.tap(find.text('Enviar link'));
    await tester.pumpAndSettle();
    expect(sent, '(84) 99999-0000');
    expect(find.text('Confira o seu e-mail'), findsOneWidget);
  });

  testWidgets('refuses a login that is neither an e-mail nor a phone with area code', (tester) async {
    var called = false;
    await pumpScreen(tester, '12345', (_) async => called = true);
    await tester.tap(find.text('Enviar link'));
    await tester.pump();
    expect(find.text('Informe um e-mail ou um celular com DDD'), findsOneWidget);
    expect(called, isFalse);
  });

  testWidgets('explains the way without an e-mail', (tester) async {
    await pumpScreen(tester, '', (_) async {});
    expect(find.text(noEmailHelp), findsOneWidget);
  });

  testWidgets('shows why it could not send', (tester) async {
    await pumpScreen(tester, 'dono@escola.com', (_) async => throw const FormatException('x'));
    await tester.tap(find.text('Enviar link'));
    await tester.pumpAndSettle();
    expect(find.text('Algo deu errado. Tente de novo.'), findsOneWidget);
    expect(find.text('Confira o seu e-mail'), findsNothing);
  });

  testWidgets('lets the person send again', (tester) async {
    await pumpScreen(tester, 'dono@escola.com', (_) async {});
    await tester.tap(find.text('Enviar link'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enviar de novo'));
    await tester.pump();
    expect(find.text('Enviar link'), findsOneWidget);
  });
}
