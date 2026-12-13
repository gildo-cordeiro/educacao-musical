import 'package:escola_musica/screens/room_form_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('requires a name', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RoomFormScreen()));
    await tester.enterText(find.byType(TextFormField), '   ');
    await tester.tap(find.text('Salvar'));
    await tester.pump();
    expect(find.text('Informe o nome'), findsOneWidget);
  });

  testWidgets('edits an existing room', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RoomFormScreen(room: {'id': 1, 'name': 'Sala 1'})));
    expect(find.text('Editar sala'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Sala 1'), findsOneWidget);
  });
}
