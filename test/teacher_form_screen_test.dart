import 'package:escola_musica/screens/teacher_form_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpForm(WidgetTester tester, {String? email, bool invitePending = false}) async {
    await tester.pumpWidget(MaterialApp(
      home: TeacherFormScreen(
        teacher: email == null ? null : {'id': 7, 'name': 'Ana', 'active': true},
        instruments: const [
          {'id': 1, 'name': 'Bateria'},
        ],
        email: email,
        invitePending: invitePending,
      ),
    ));
  }

  Finder emailField() => find.widgetWithText(TextFormField, 'E-mail para entrar no app');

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

  testWidgets('a new teacher can be saved without e-mail and is told about the invite', (tester) async {
    await pumpForm(tester);
    expect(find.text('Ao salvar, você recebe um código de convite para mandar ao professor pelo WhatsApp'), findsOneWidget);
    expect(find.text('Gerar novo convite'), findsNothing);
  });

  testWidgets('rejects an invalid e-mail', (tester) async {
    await pumpForm(tester);
    await tester.enterText(emailField(), 'ana@escola');
    await tester.tap(find.text('Salvar'));
    await tester.pump();
    expect(find.text('Informe um e-mail válido'), findsOneWidget);
  });

  testWidgets('a new invite code can be made until the e-mail changes', (tester) async {
    await pumpForm(tester, email: 'ana@escola.com', invitePending: true);
    expect(find.text('Convite ainda não aceito'), findsOneWidget);
    expect(find.text('Gerar novo convite'), findsOneWidget);

    await tester.enterText(emailField(), 'ana@escola.com.br');
    await tester.pump();
    expect(find.text('Gerar novo convite'), findsNothing);
    expect(find.text('Ao salvar, você recebe um código de convite para mandar ao professor pelo WhatsApp'), findsOneWidget);
  });

  testWidgets('a teacher who already logs in shows it', (tester) async {
    await pumpForm(tester, email: 'ana@escola.com');
    expect(find.text('Já entra no app com este e-mail'), findsOneWidget);
    expect(find.text('Gerar novo convite'), findsNothing);
  });
}
