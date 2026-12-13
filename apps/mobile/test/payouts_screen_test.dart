import 'package:escola_musica/screens/payouts_screen.dart';
import 'package:escola_musica/theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fixtures/payouts.dart';

void main() {
  late List<(List<int>, DateTime)> marked;
  late List<int> undone;

  Future<void> pump(WidgetTester tester, List<Map<String, dynamic>> payouts) async {
    marked = [];
    undone = [];
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: appTheme,
      home: Scaffold(
        body: PayoutsView(
          payouts: payouts,
          markPaid: (ids, paidOn) async => marked.add((ids, paidOn)),
          undo: (id) async => undone.add(id),
        ),
      ),
    ));
  }

  final payouts = [
    payout(1, 'Bia', amount: 75),
    payout(2, 'Caio', amount: 50),
    payout(3, 'Duda', amount: 60, paidOn: '2027-03-12'),
    payout(4, 'Edu', teacherId: 2, teacher: 'Beto', pixKey: null, amount: 40),
  ];

  testWidgets('shows totals, teachers with their Pix key and each payout', (tester) async {
    await pump(tester, payouts);
    expect(tester.takeException(), isNull);
    expect(find.text('R\$ 225,00'), findsOneWidget);
    expect(find.text('R\$ 165,00'), findsOneWidget);
    expect(find.text('Pix: ana@pix.com'), findsOneWidget);
    expect(find.text('Sem chave Pix cadastrada'), findsOneWidget);
    expect(find.text('Pagar tudo · R\$ 125,00'), findsOneWidget);
    expect(find.textContaining('Pago em 12/03/2027', findRichText: true), findsOneWidget);
  });

  testWidgets('copies the Pix key', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'];
      return null;
    });
    await pump(tester, payouts);
    await tester.tap(find.byTooltip('Copiar chave Pix'));
    await tester.pump();
    expect(copied, 'ana@pix.com');
    expect(find.text('Chave Pix copiada.'), findsOneWidget);
  });

  testWidgets('pays all pending payouts of a teacher with today as the date', (tester) async {
    await pump(tester, payouts);
    await tester.tap(find.text('Pagar tudo · R\$ 125,00'));
    await tester.pumpAndSettle();
    expect(find.text('R\$ 125,00 para Ana (2 alunos).'), findsOneWidget);
    await tester.tap(find.text('Marcar como pago'));
    await tester.pumpAndSettle();
    expect(marked.single.$1, [1, 2]);
    expect(marked.single.$2, DateUtils.dateOnly(DateTime.now()));
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('marks one payout as paid', (tester) async {
    await pump(tester, payouts);
    await tester.tap(find.byTooltip('Marcar como pago').first);
    await tester.pumpAndSettle();
    expect(find.text('R\$ 75,00 para Ana (1 aluno).'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Marcar como pago'));
    await tester.pumpAndSettle();
    expect(marked.single.$1, [1]);
  });

  testWidgets('undoes a payment after confirming', (tester) async {
    await pump(tester, payouts);
    await tester.ensureVisible(find.byTooltip('Desfazer pagamento'));
    await tester.tap(find.byTooltip('Desfazer pagamento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Desfazer'));
    await tester.pumpAndSettle();
    expect(undone, [3]);
  });

  testWidgets('empty month', (tester) async {
    await pump(tester, []);
    expect(find.textContaining('Nenhum repasse neste mês.'), findsOneWidget);
  });
}
