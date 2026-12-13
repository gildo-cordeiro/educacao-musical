import 'package:escola_musica/screens/instrument_form_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('requires a name', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: InstrumentFormScreen()));
    await tester.tap(find.text('Salvar'));
    await tester.pump();
    expect(find.text('Informe o nome'), findsOneWidget);
  });

  testWidgets('shows the saved price tier', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: InstrumentFormScreen(instrument: {'id': 2, 'name': 'Bateria', 'price_tier': 'drums'}),
    ));
    final button = tester.widget<SegmentedButton<String>>(find.byType(SegmentedButton<String>));
    expect(button.selected, {'drums'});
    expect(find.widgetWithText(TextFormField, 'Bateria'), findsOneWidget);
  });
}
