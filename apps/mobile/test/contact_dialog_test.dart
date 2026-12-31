import 'package:escola_musica/domain/contact.dart';
import 'package:escola_musica/screens/change_password_dialog.dart';
import 'package:escola_musica/screens/contact_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpContact(WidgetTester tester, ContactKind kind, SaveContact save, {bool isLogin = true}) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ContactDialog(kind: kind, isLogin: isLogin, save: save),
        ),
      ),
    );
  }

  testWidgets('a phone is saved formatted, only with the current password', (tester) async {
    String? savedValue, savedPassword;
    await pumpContact(tester, ContactKind.phone, (value, password) async {
      savedValue = value;
      savedPassword = password;
    });
    await tester.enterText(find.widgetWithText(TextFormField, 'Novo celular com DDD'), '85912345678');
    await tester.tap(find.text('Salvar'));
    await tester.pump();
    expect(find.text('Digite a sua senha atual'), findsOneWidget);
    expect(savedValue, isNull);
    await tester.enterText(find.widgetWithText(TextFormField, 'Sua senha atual'), 'segredo');
    await tester.tap(find.text('Salvar'));
    await tester.pump();
    expect(savedValue, '(85) 91234-5678');
    expect(savedPassword, 'segredo');
  });

  testWidgets('refuses a phone without area code', (tester) async {
    var called = false;
    await pumpContact(tester, ContactKind.phone, (_, _) async => called = true);
    await tester.enterText(find.widgetWithText(TextFormField, 'Novo celular com DDD'), '12345');
    await tester.enterText(find.widgetWithText(TextFormField, 'Sua senha atual'), 'segredo');
    await tester.tap(find.text('Salvar'));
    await tester.pump();
    expect(find.text('Informe o celular com DDD'), findsOneWidget);
    expect(called, isFalse);
  });

  testWidgets('an e-mail change says a link was sent, and that a login only changes after it', (tester) async {
    String? savedValue;
    await pumpContact(tester, ContactKind.email, (value, _) async => savedValue = value);
    await tester.enterText(find.widgetWithText(TextFormField, 'E-mail'), 'Ana@Exemplo.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'Sua senha atual'), 'segredo');
    await tester.tap(find.text('Enviar link'));
    await tester.pumpAndSettle();
    expect(savedValue, 'Ana@Exemplo.com');
    expect(find.text('Confira o seu e-mail'), findsOneWidget);
    expect(find.textContaining('Enviamos um link para ana@exemplo.com'), findsOneWidget);
    expect(find.textContaining('O seu login só muda depois dessa confirmação.'), findsOneWidget);
  });

  testWidgets('a wrong current password is explained', (tester) async {
    await pumpContact(tester, ContactKind.email, (_, _) async => throw const WrongPassword());
    await tester.enterText(find.widgetWithText(TextFormField, 'E-mail'), 'ana@exemplo.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'Sua senha atual'), 'errada');
    await tester.tap(find.text('Enviar link'));
    await tester.pumpAndSettle();
    expect(find.text(wrongPasswordMessage), findsOneWidget);
  });

  testWidgets('a new password needs the current one, 6 characters and a matching repetition', (tester) async {
    String? current, next;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChangePasswordDialog(
            save: (c, n) async {
              current = c;
              next = n;
            },
          ),
        ),
      ),
    );
    await tester.enterText(find.widgetWithText(TextFormField, 'Senha atual'), 'antiga1');
    await tester.enterText(find.widgetWithText(TextFormField, 'Senha nova'), '123');
    await tester.tap(find.text('Salvar senha'));
    await tester.pump();
    expect(find.text('Use pelo menos 6 caracteres'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Senha nova'), '123456');
    await tester.enterText(find.widgetWithText(TextFormField, 'Repita a senha nova'), '654321');
    await tester.tap(find.text('Salvar senha'));
    await tester.pump();
    expect(find.text('As senhas não são iguais'), findsOneWidget);
    expect(current, isNull);
    await tester.enterText(find.widgetWithText(TextFormField, 'Repita a senha nova'), '123456');
    await tester.tap(find.text('Salvar senha'));
    await tester.pump();
    expect(current, 'antiga1');
    expect(next, '123456');
  });

  testWidgets('a wrong current password shows in the password dialog', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ChangePasswordDialog(save: (_, _) async => throw const WrongPassword())),
      ),
    );
    await tester.enterText(find.widgetWithText(TextFormField, 'Senha atual'), 'errada');
    await tester.enterText(find.widgetWithText(TextFormField, 'Senha nova'), '123456');
    await tester.enterText(find.widgetWithText(TextFormField, 'Repita a senha nova'), '123456');
    await tester.tap(find.text('Salvar senha'));
    await tester.pumpAndSettle();
    expect(find.text(wrongPasswordMessage), findsOneWidget);
  });
}
