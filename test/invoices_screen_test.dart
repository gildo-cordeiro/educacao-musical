import 'package:escola_musica/screens/invoices_screen.dart';
import 'package:escola_musica/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'invoices_test.dart' show invoice;

void main() {
  Future<void> pump(WidgetTester tester, List<Map<String, dynamic>> invoices) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: appTheme,
      home: Scaffold(body: InvoicesView(invoices: invoices)),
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
}
