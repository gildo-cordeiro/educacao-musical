import 'package:escola_musica/formatters.dart';
import 'package:escola_musica/screens/record_payment_dialog.dart';
import 'package:escola_musica/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fixtures/invoices.dart';

void main() {
  Future<void> pump(WidgetTester tester, SavePayment save) async {
    await tester.pumpWidget(MaterialApp(
      theme: appTheme,
      home: Scaffold(body: RecordPaymentDialog(invoice: invoice('Ana', 'open', amount: 150), save: save)),
    ));
  }

  testWidgets('saves a Pix payment dated today with no fee', (tester) async {
    ({DateTime paidOn, String method, num cardFee})? saved;
    await pump(tester, ({required paidOn, required method, required cardFee}) async =>
        saved = (paidOn: paidOn, method: method, cardFee: cardFee));
    expect(find.text('Ana · ${formatCurrency(150)}'), findsOneWidget);
    expect(find.text('Taxa da maquininha (R\$)'), findsNothing);
    await tester.tap(find.text('Confirmar'));
    await tester.pump();
    expect(saved?.method, 'pix');
    expect(saved?.cardFee, 0);
    expect(saved?.paidOn, DateUtils.dateOnly(DateTime.now()));
  });

  testWidgets('card asks for the machine fee and checks it', (tester) async {
    num? fee;
    await pump(tester, ({required paidOn, required method, required cardFee}) async => fee = cardFee);
    await tester.tap(find.text('Cartão'));
    await tester.pump();
    await tester.enterText(find.byType(TextFormField), '20000');
    await tester.tap(find.text('Confirmar'));
    await tester.pump();
    expect(find.text('A taxa precisa ser menor que a mensalidade'), findsOneWidget);
    expect(fee, isNull);

    await tester.enterText(find.byType(TextFormField), '450');
    await tester.tap(find.text('Confirmar'));
    await tester.pump();
    expect(fee, 4.5);
  });
}
