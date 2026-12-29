import 'package:escola_musica/api/api_client.dart';
import 'package:escola_musica/screens/delete_button.dart';
import 'package:escola_musica/screens/room_form_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  Object? popped;

  Future<void> open(WidgetTester tester, Future<void> Function() delete) async {
    popped = null;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async {
              popped = await Navigator.of(context).push<Object>(MaterialPageRoute(
                builder: (_) => Scaffold(
                  appBar: AppBar(actions: [
                    DeleteButton(what: 'a sala Sala 1', delete: delete, inUseMessage: 'Sala em uso.'),
                  ]),
                ),
              ));
            },
            child: const Text('abrir'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Excluir'));
    await tester.pumpAndSettle();
    expect(find.text('Excluir a sala Sala 1?'), findsOneWidget);
  }

  testWidgets('deletes after confirming and closes the screen', (tester) async {
    var calls = 0;
    await open(tester, () async => calls++);
    await tester.tap(find.widgetWithText(FilledButton, 'Excluir'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(popped, true);
  });

  testWidgets('cancelling deletes nothing', (tester) async {
    var calls = 0;
    await open(tester, () async => calls++);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(find.byTooltip('Excluir'), findsOneWidget);
  });

  testWidgets('a record in use stays, with its own message', (tester) async {
    await open(tester, () async => throw const PostgrestException(message: 'fk', code: '23503'));
    await tester.tap(find.widgetWithText(FilledButton, 'Excluir'));
    await tester.pumpAndSettle();
    expect(find.text('Sala em uso.'), findsOneWidget);
    expect(find.byTooltip('Excluir'), findsOneWidget);
  });

  testWidgets('a record the API says is in use stays, with its own message', (tester) async {
    await open(tester, () async => throw const ApiException(409));
    await tester.tap(find.widgetWithText(FilledButton, 'Excluir'));
    await tester.pumpAndSettle();
    expect(find.text('Sala em uso.'), findsOneWidget);
    expect(find.byTooltip('Excluir'), findsOneWidget);
  });

  testWidgets('a record with history shows the database message', (tester) async {
    const message = 'Este aluno tem mensalidade paga ou presença marcada e não pode ser excluído. Marque como inativo.';
    await open(tester, () async => throw const PostgrestException(message: message, code: 'P0001'));
    await tester.tap(find.widgetWithText(FilledButton, 'Excluir'));
    await tester.pumpAndSettle();
    expect(find.text(message), findsOneWidget);
  });

  testWidgets('only an existing record can be deleted', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RoomFormScreen()));
    expect(find.byTooltip('Excluir'), findsNothing);
    await tester.pumpWidget(const MaterialApp(home: RoomFormScreen(room: {'id': 1, 'name': 'Sala 1'})));
    expect(find.byTooltip('Excluir'), findsOneWidget);
  });
}
