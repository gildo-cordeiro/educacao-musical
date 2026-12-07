import 'package:escola_musica/screens/invoices_screen.dart';
import 'package:escola_musica/screens/record_payment_dialog.dart';
import 'package:escola_musica/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fixtures/invoices.dart';

void main() {
  Future<void> pump(WidgetTester tester, List<Map<String, dynamic>> invoices,
      {VoidCallback? onChanged,
      SavePayment? savePayment,
      Future<bool> Function(Map<String, dynamic>)? undoPayment}) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: appTheme,
      home: Scaffold(
        body: InvoicesView(invoices: invoices, onChanged: onChanged ?? () {}, savePayment: savePayment, undoPayment: undoPayment),
      ),
    ));
  }

  final invoices = [
    invoice('Ana', 'overdue', amount: 200),
    invoice('Bia', 'paid', amount: 150),
    invoice('Caio', 'open', amount: 100),
  ];

  testWidgets('shows totals, statuses and a WhatsApp button only for overdue or due soon', (tester) async {
    await pump(tester, invoices);
    expect(tester.takeException(), isNull);
    expect(find.text('R\$ 450,00'), findsOneWidget);
    expect(find.text('R\$ 150,00'), findsNWidgets(1));
    expect(find.text('R\$ 300,00'), findsOneWidget);
    expect(find.textContaining('Atrasada', findRichText: true), findsWidgets);
    expect(find.byTooltip('Lembrar pelo WhatsApp'), findsOneWidget);
  });

  testWidgets('filters by status and searches by student', (tester) async {
    await pump(tester, invoices);
    await tester.ensureVisible(find.text('Paga (1)'));
    await tester.tap(find.text('Paga (1)'));
    await tester.pump();
    expect(find.text('Bia · Violão'), findsOneWidget);
    expect(find.text('Ana · Violão'), findsNothing);

    await tester.ensureVisible(find.text('Todas (3)'));
    await tester.tap(find.text('Todas (3)'));
    await tester.enterText(find.byType(TextField), 'cai');
    await tester.pump();
    expect(find.text('Caio · Violão'), findsOneWidget);
    expect(find.text('Bia · Violão'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zé');
    await tester.pump();
    expect(find.text('Nenhuma mensalidade encontrada.'), findsOneWidget);
  });

  testWidgets('empty month', (tester) async {
    await pump(tester, []);
    expect(find.text('Nenhuma mensalidade neste mês.'), findsOneWidget);
  });

  testWidgets('paid invoices show how they were paid; open ones can be paid', (tester) async {
    await pump(tester, invoices);
    expect(find.textContaining('Paga em 05/03/2027 · Pix', findRichText: true), findsOneWidget);
    expect(find.byTooltip('Dar baixa'), findsNWidgets(2));
    expect(find.byTooltip('Desfazer pagamento'), findsOneWidget);

  });

  testWidgets('recording a payment reloads the month', (tester) async {
    var changed = 0;
    await pump(tester, invoices,
        onChanged: () => changed++,
        savePayment: ({required paidOn, required method, required cardFee}) async {});
    await tester.tap(find.text('Caio · Violão'));
    await tester.pumpAndSettle();
    expect(find.text('Dar baixa'), findsOneWidget);
    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();
    expect(changed, 1);
    expect(find.text('Dar baixa'), findsNothing);
  });

  testWidgets('undoing asks first and tells when the payout was kept', (tester) async {
    var changed = 0;
    await pump(tester, invoices, onChanged: () => changed++, undoPayment: (_) async => true);
    await tester.tap(find.byTooltip('Desfazer pagamento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(changed, 0);

    await tester.tap(find.byTooltip('Desfazer pagamento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Desfazer'));
    await tester.pumpAndSettle();
    expect(changed, 1);
    expect(find.textContaining('foi mantido'), findsOneWidget);
  });
}
