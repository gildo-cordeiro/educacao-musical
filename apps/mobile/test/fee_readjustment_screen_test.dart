import 'package:escola_musica/domain/fee_readjustment.dart';
import 'package:escola_musica/screens/fee_readjustment_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

FeeDifference _difference(int id, String plan, String instrument, num current, num planFee) => FeeDifference(
      enrollmentId: id,
      studentName: 'Aluno $id',
      instrumentName: instrument,
      planName: plan,
      currentFee: current,
      planFee: planFee,
    );

final _differences = [
  _difference(1, 'Start', 'Violão', 60, 70),
  _difference(2, 'Start', 'Teclado', 60, 70),
  _difference(3, 'Start', 'Violão', 50, 70),
  _difference(4, 'Comfort', 'Teclado', 120, 140),
];

const _summary = FeeReadjustmentSummary(
  enrollments: 3,
  openInvoices: 7,
  paidInvoicesKept: 0,
  monthlyBefore: 240,
  monthlyAfter: 280,
);

Future<void> _pump(
  WidgetTester tester, {
  required List<List<int>> previews,
  List<String>? months,
  List<List<int>>? applied,
}) async {
  await tester.binding.setSurfaceSize(const Size(800, 2000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => TextButton(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => FeeReadjustmentScreen(
            differences: _differences,
            now: DateTime(2026, 12, 31),
            preview: (month, ids) async {
              months?.add(month);
              previews.add(ids);
              return _summary;
            },
            apply: (month, ids) async {
              months?.add(month);
              applied?.add(ids);
              return _summary;
            },
          ),
        )),
        child: const Text('abrir'),
      ),
    ),
  ));
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('starts on next month with the main group of each plan chosen and shows the summary', (tester) async {
    final previews = <List<int>>[];
    final months = <String>[];
    await _pump(tester, previews: previews, months: months);
    expect(months.last, '2027-01');
    expect(previews.last, [1, 2, 4]);
    expect(find.textContaining('7 cobranças em aberto de janeiro de 2027 em diante serão atualizadas'), findsOneWidget);
    expect(find.text('Reajustar 3 matrículas'), findsOneWidget);
    expect(find.textContaining('Parece um valor combinado à parte'), findsOneWidget);
  });

  testWidgets('including the unchecked group asks for a new summary', (tester) async {
    final previews = <List<int>>[];
    await _pump(tester, previews: previews);
    await tester.tap(find.byType(CheckboxListTile).at(1));
    await tester.pumpAndSettle();
    expect(previews.last, [1, 2, 3, 4]);
    expect(find.text('Reajustar 4 matrículas'), findsOneWidget);
  });

  testWidgets('an empty choice blocks the button', (tester) async {
    await _pump(tester, previews: []);
    await tester.tap(find.byType(CheckboxListTile).at(0));
    await tester.tap(find.byType(CheckboxListTile).at(2));
    await tester.pumpAndSettle();
    expect(find.text('Escolha ao menos um grupo de matrículas.'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
  });

  testWidgets('confirming sends the chosen enrollments and closes the screen', (tester) async {
    final applied = <List<int>>[];
    await _pump(tester, previews: [], applied: applied);
    await tester.tap(find.text('Reajustar 3 matrículas'));
    await tester.pumpAndSettle();
    expect(applied, [
      [1, 2, 4],
    ]);
    expect(find.text('Reajustar mensalidades'), findsNothing);
  });
}
