import 'package:escola_musica/screens/teacher_form_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const anaLogin = '5584999990000@tel.invalid';

  Future<void> pumpForm(WidgetTester tester, {String? phone, String? loginEmail, bool invitePending = false}) async {
    await tester.pumpWidget(MaterialApp(
      home: TeacherFormScreen(
        teacher: phone == null ? null : {'id': 7, 'name': 'Ana', 'phone': phone, 'active': true},
        instruments: const [
          {'id': 1, 'name': 'Bateria'},
        ],
        loginEmail: loginEmail,
        invitePending: invitePending,
      ),
    ));
  }

  Finder phoneField() => find.widgetWithText(TextFormField, 'Celular / WhatsApp');
  const inviteHelp = 'É o login do professor. Ao salvar, você recebe um código de convite para mandar pelo WhatsApp';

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

  testWidgets('a new teacher is told the phone is the login', (tester) async {
    await pumpForm(tester);
    expect(find.text(inviteHelp), findsOneWidget);
    expect(find.text('Gerar novo convite'), findsNothing);
  });

  testWidgets('rejects a phone without the area code', (tester) async {
    await pumpForm(tester);
    await tester.enterText(phoneField(), '9999-0000');
    await tester.tap(find.text('Salvar'));
    await tester.pump();
    expect(find.text('Informe o celular com DDD'), findsOneWidget);
  });

  testWidgets('a teacher with a login cannot have the phone erased', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpForm(tester, phone: '(84) 99999-0000', loginEmail: anaLogin);
    await tester.enterText(phoneField(), '');
    await tester.tap(find.text('Salvar'));
    await tester.pump();
    expect(find.text('O professor entra no app com o celular; não deixe vazio'), findsOneWidget);
  });

  testWidgets('a new invite code can be made until the phone changes', (tester) async {
    await pumpForm(tester, phone: '(84) 99999-0000', loginEmail: anaLogin, invitePending: true);
    expect(find.text('Convite ainda não aceito'), findsOneWidget);
    expect(find.text('Gerar novo convite'), findsOneWidget);

    await tester.enterText(phoneField(), '84 98888-0000');
    await tester.pump();
    expect(find.text('Gerar novo convite'), findsNothing);
    expect(find.text(inviteHelp), findsOneWidget);
  });

  testWidgets('a teacher who already logs in can get a code for a new password', (tester) async {
    await pumpForm(tester, phone: '(84) 99999-0000', loginEmail: anaLogin);
    expect(find.text('Já entra no app com este celular'), findsOneWidget);
    expect(find.text('Gerar código para nova senha'), findsOneWidget);
    expect(find.text('Gerar novo convite'), findsNothing);
  });

  testWidgets('the same phone typed differently is not a new login', (tester) async {
    await pumpForm(tester, phone: '(84) 99999-0000', loginEmail: anaLogin);
    await tester.enterText(phoneField(), '+55 84 99999-0000');
    await tester.pump();
    expect(find.text('Já entra no app com este celular'), findsOneWidget);
  });

  testWidgets('an old e-mail login is kept', (tester) async {
    await pumpForm(tester, phone: '84999990000', loginEmail: 'ana@escola.com');
    expect(find.text('Entra no app com o e-mail ana@escola.com'), findsOneWidget);
  });
}
