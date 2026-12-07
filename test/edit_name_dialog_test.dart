import 'package:escola_musica/screens/edit_name_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpDialog(WidgetTester tester, Future<void> Function(String) save,
      {String? initialName}) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: EditNameDialog(initialName: initialName, save: save)),
    ));
  }

  testWidgets('requires a name', (tester) async {
    var saved = false;
    await pumpDialog(tester, (_) async => saved = true);
    await tester.enterText(find.byType(TextFormField), '   ');
    await tester.tap(find.text('Salvar'));
    await tester.pump();
    expect(find.text('Informe seu nome'), findsOneWidget);
    expect(saved, isFalse);
  });

  testWidgets('saves the trimmed name', (tester) async {
    String? saved;
    await pumpDialog(tester, (name) async => saved = name, initialName: 'Gil');
    expect(find.widgetWithText(TextFormField, 'Gil'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), ' Gildo Cordeiro ');
    await tester.tap(find.text('Salvar'));
    await tester.pump();
    expect(saved, 'Gildo Cordeiro');
  });
}
