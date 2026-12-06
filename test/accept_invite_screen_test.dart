import 'package:escola_musica/screens/accept_invite_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpScreen(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: AcceptInviteScreen()));
  }

  testWidgets('requires a phone with area code and a numeric code', (tester) async {
    await pumpScreen(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Celular com DDD'), '9999-0000');
    await tester.enterText(find.widgetWithText(TextFormField, 'Código do convite'), '12ab');
    await tester.tap(find.text('Entrar'));
    await tester.pump();
    expect(find.text('Informe o celular com DDD'), findsOneWidget);
    expect(find.text('Digite o código, só com números'), findsOneWidget);
  });
}
