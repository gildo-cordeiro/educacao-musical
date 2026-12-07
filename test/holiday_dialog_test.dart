import 'package:escola_musica/screens/holiday_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpDialog(WidgetTester tester, Future<void> Function(DateTime, String?) save) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: HolidayDialog(date: DateTime(2026, 12, 25), save: save)),
    ));
  }

  testWidgets('saves the day with an optional name', (tester) async {
    (DateTime, String?)? saved;
    await pumpDialog(tester, (date, name) async => saved = (date, name));
    expect(find.textContaining('Sexta, 25 de dezembro de 2026'), findsOneWidget);
    await tester.enterText(find.byType(TextField), ' Natal ');
    await tester.tap(find.widgetWithText(FilledButton, 'Marcar feriado'));
    await tester.pump();
    expect(saved, (DateTime(2026, 12, 25), 'Natal'));
  });

  testWidgets('a blank name is saved as none', (tester) async {
    (DateTime, String?)? saved;
    await pumpDialog(tester, (date, name) async => saved = (date, name));
    await tester.tap(find.widgetWithText(FilledButton, 'Marcar feriado'));
    await tester.pump();
    expect(saved, (DateTime(2026, 12, 25), null));
  });
}
