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
