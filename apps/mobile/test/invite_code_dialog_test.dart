import 'package:escola_musica/screens/invite_code_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('the message greets the teacher and has the code', () {
    final message = teacherInviteMessage('Ana', '12345678');
    expect(message, startsWith('Olá, Ana!'));
    expect(message, contains('código: 12345678'));
    expect(message, contains('Recebi um convite'));
  });

  test('the invite names the school when it is known', () {
    expect(teacherInviteMessage('Ana', '1', schoolName: 'Escola Nova'), contains('app da escola Escola Nova.'));
    expect(passwordResetMessage('Ana', '1', schoolName: 'Escola Nova'), contains('app da escola Escola Nova.'));
    expect(teacherInviteMessage('Ana', '1'), contains('app da escola.'));
  });

  test('the new password message has the code and where to type it', () {
    final message = passwordResetMessage('Ana', '12345678');
    expect(message, startsWith('Olá, Ana!'));
    expect(message, contains('nova senha'));
    expect(message, contains('código: 12345678'));
    expect(message, contains('Recebi um convite'));
  });

  testWidgets('a new password code has its own title', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: InviteCodeDialog(name: 'Ana', phone: null, code: '1', reset: true)),
    ));
    expect(find.text('Código para nova senha'), findsOneWidget);
  });

  Future<void> pumpDialog(WidgetTester tester, String? phone) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: InviteCodeDialog(name: 'Ana', phone: phone, code: '12345678'),
      ),
    ));
  }

  testWidgets('offers WhatsApp when the teacher has a phone', (tester) async {
    await pumpDialog(tester, '84 99999-0000');
    expect(find.text('Enviar pelo WhatsApp'), findsOneWidget);
    expect(find.text('Copiar mensagem'), findsOneWidget);
  });

  testWidgets('without a phone, only copying is offered', (tester) async {
    await pumpDialog(tester, null);
    expect(find.text('Enviar pelo WhatsApp'), findsNothing);
    expect(find.textContaining('sem telefone na ficha'), findsOneWidget);
    expect(find.text('Copiar mensagem'), findsOneWidget);
  });
}
