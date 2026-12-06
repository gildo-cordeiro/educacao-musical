import 'package:escola_musica/screens/invite_link_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const link = 'https://x.supabase.co/auth/v1/verify?token=abc&type=invite';

  test('the message greets the teacher and ends with the link', () {
    final message = teacherInviteMessage('Ana', link);
    expect(message, startsWith('Olá, Ana!'));
    expect(message, endsWith(link));
  });

  Future<void> pumpDialog(WidgetTester tester, String? phone) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: InviteLinkDialog(name: 'Ana', phone: phone, link: link)),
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
