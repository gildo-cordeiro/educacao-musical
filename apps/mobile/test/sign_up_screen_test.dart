import 'package:escola_musica/screens/sign_up_screen.dart';
import 'package:escola_musica/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> fill(WidgetTester tester, {String email = 'nina@escola.com', String password = '123456'}) async {
    await tester.enterText(find.widgetWithText(TextFormField, 'Seu nome'), 'Nina');
    await tester.enterText(find.widgetWithText(TextFormField, 'E-mail'), email);
    await tester.enterText(find.widgetWithText(TextFormField, 'Senha'), password);
  }

  Future<void> pumpScreen(WidgetTester tester, SignUp signUp) async {
    await tester.pumpWidget(MaterialApp(theme: appTheme, home: SignUpScreen(signUp: signUp)));
  }

  testWidgets('validates the fields before signing up', (tester) async {
    var calls = 0;
    await pumpScreen(tester, (name, email, password) async => ++calls > 0);
    await fill(tester, email: 'sem-arroba', password: '123');
    await tester.tap(find.text('Criar login'));
    await tester.pump();
    expect(find.text('Informe um e-mail válido'), findsOneWidget);
    expect(find.text('Use pelo menos 6 caracteres'), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets('sends the name, the lowercase e-mail and the password', (tester) async {
    List<String>? sent;
    await pumpScreen(tester, (name, email, password) async {
      sent = [name, email, password];
      return false;
    });
    await fill(tester, email: 'Nina@Escola.com');
    await tester.tap(find.text('Criar login'));
    await tester.pump();
    expect(sent, ['Nina', 'nina@escola.com', '123456']);
  });

  testWidgets('when the e-mail must be confirmed, says so', (tester) async {
    await pumpScreen(tester, (name, email, password) async => false);
    await fill(tester);
    await tester.tap(find.text('Criar login'));
    await tester.pump();
    expect(find.textContaining('link de confirmação'), findsOneWidget);
  });
}
