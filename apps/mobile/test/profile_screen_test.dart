import 'package:escola_musica/domain/contact.dart';
import 'package:escola_musica/screens/profile_screen.dart';
import 'package:escola_musica/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpScreen(
    WidgetTester tester, {
    required String login,
    ProfileEmail? email,
    String? name = 'Gildo Cordeiro',
    Future<void> Function(String)? saveName,
    ValueChanged<String>? onNameChanged,
    void Function(String)? onSaveEmail,
  }) async {
    final answer = email ?? ProfileEmail(email: null, confirmed: false, viaPhone: login.endsWith('@tel.invalid'));
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: ProfileScreen(
          name: name,
          roleLine: 'Administrador · Educação Musical',
          login: login,
          loadEmail: () async => answer,
          saveName: saveName ?? (_) async {},
          savePhone: (_, _) async {},
          saveEmail: (email, _) async => onSaveEmail?.call(email),
          changePassword: (_, _) async {},
          currentLogin: () => login,
          onNameChanged: onNameChanged,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a phone login shows the phone, the contact e-mail and that it is not confirmed', (tester) async {
    await pumpScreen(
      tester,
      login: '5585987654321@tel.invalid',
      email: const ProfileEmail(email: 'ana@exemplo.com', confirmed: false, viaPhone: true),
    );
    expect(find.text('(85) 98765-4321'), findsOneWidget);
    expect(find.text('ana@exemplo.com'), findsOneWidget);
    expect(find.text('Falta confirmar'), findsOneWidget);
  });

  testWidgets('offers to register an e-mail when there is none', (tester) async {
    await pumpScreen(tester, login: '5585987654321@tel.invalid');
    expect(find.text('Nenhum e-mail cadastrado'), findsOneWidget);
    expect(find.text('Cadastrar'), findsOneWidget);
  });

  testWidgets('an e-mail login shows the e-mail as the login and has no phone row', (tester) async {
    await pumpScreen(
      tester,
      login: 'gildo@exemplo.com',
      email: const ProfileEmail(email: 'gildo@exemplo.com', confirmed: true, viaPhone: false),
    );
    expect(find.text('gildo@exemplo.com'), findsOneWidget);
    expect(find.text('É o seu login.'), findsOneWidget);
    expect(find.text('Celular'), findsNothing);
  });

  testWidgets('changes the name and tells the home', (tester) async {
    String? saved, told;
    await pumpScreen(
      tester,
      login: 'gildo@exemplo.com',
      saveName: (name) async => saved = name,
      onNameChanged: (name) => told = name,
    );
    await tester.tap(find.text('Mudar').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Gildo C.');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(saved, 'Gildo C.');
    expect(told, 'Gildo C.');
    expect(find.text('Gildo C.'), findsOneWidget);
  });

  testWidgets('opens the password dialog', (tester) async {
    await pumpScreen(tester, login: 'gildo@exemplo.com');
    await tester.tap(find.text('Mudar').last);
    await tester.pumpAndSettle();
    expect(find.text('Mudar senha'), findsOneWidget);
  });

  testWidgets('changing the phone shows the new login and asks the e-mail again', (tester) async {
    var login = '5585987654321@tel.invalid';
    var loads = 0;
    String? savedPhone;
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: ProfileScreen(
          name: 'Gildo',
          roleLine: 'Professor',
          login: login,
          loadEmail: () async {
            loads++;
            return const ProfileEmail(email: null, confirmed: false, viaPhone: true);
          },
          saveName: (_) async {},
          savePhone: (phone, _) async {
            savedPhone = phone;
            login = '5585912345678@tel.invalid';
          },
          saveEmail: (_, _) async {},
          changePassword: (_, _) async {},
          currentLogin: () => login,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mudar').at(1));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Novo celular com DDD'), '85912345678');
    await tester.enterText(find.widgetWithText(TextFormField, 'Sua senha atual'), 'segredo');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(savedPhone, '(85) 91234-5678');
    expect(find.text('(85) 91234-5678'), findsOneWidget);
    expect(loads, 2);
  });

  testWidgets('changing the e-mail sends the link and asks the e-mail again', (tester) async {
    String? savedEmail;
    await pumpScreen(tester, login: 'gildo@exemplo.com', onSaveEmail: (email) => savedEmail = email);
    await tester.tap(find.text('Mudar').at(1));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'E-mail'), 'novo@exemplo.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'Sua senha atual'), 'segredo');
    await tester.tap(find.text('Enviar link'));
    await tester.pumpAndSettle();
    expect(savedEmail, 'novo@exemplo.com');
    expect(find.text('Confira o seu e-mail'), findsOneWidget);
  });
}
