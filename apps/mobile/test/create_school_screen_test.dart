import 'package:escola_musica/screens/create_school_screen.dart';
import 'package:escola_musica/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpScreen(WidgetTester tester, CreateSchool create, {VoidCallback? onCreated}) async {
    await tester.pumpWidget(MaterialApp(
      theme: appTheme,
      home: CreateSchoolScreen(onCreated: onCreated ?? () {}, onSignOut: () {}, create: create),
    ));
  }

  testWidgets('asks for the name before creating', (tester) async {
    var calls = 0;
    await pumpScreen(tester, (_, _) async => calls++);
    await tester.tap(find.text('Criar escola'));
    await tester.pump();
    expect(find.text('Informe o nome da escola'), findsOneWidget);
    expect(find.text('Informe um CNPJ válido'), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets('refuses a CNPJ with wrong check digits', (tester) async {
    var calls = 0;
    await pumpScreen(tester, (_, _) async => calls++);
    await tester.enterText(find.widgetWithText(TextFormField, 'Nome da escola'), 'Escola');
    await tester.enterText(find.widgetWithText(TextFormField, 'CNPJ da escola'), '11222333000180');
    await tester.tap(find.text('Criar escola'));
    await tester.pump();
    expect(find.text('Informe um CNPJ válido'), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets('creates the school with the trimmed name and moves on', (tester) async {
    List<String>? sent;
    var created = false;
    await pumpScreen(tester, (name, taxId) async => sent = [name, taxId], onCreated: () => created = true);
    await tester.enterText(find.widgetWithText(TextFormField, 'Nome da escola'), '  Escola Nova ');
    await tester.enterText(find.widgetWithText(TextFormField, 'CNPJ da escola'), '11222333000181');
    await tester.tap(find.text('Criar escola'));
    await tester.pump();
    expect(sent, ['Escola Nova', '11.222.333/0001-81']);
    expect(created, isTrue);
  });

  testWidgets('a failure shows an error and stays on the form', (tester) async {
    var created = false;
    await pumpScreen(tester, (_, _) async => throw Exception('x'), onCreated: () => created = true);
    await tester.enterText(find.widgetWithText(TextFormField, 'Nome da escola'), 'Escola');
    await tester.enterText(find.widgetWithText(TextFormField, 'CNPJ da escola'), '11222333000181');
    await tester.tap(find.text('Criar escola'));
    await tester.pump();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(created, isFalse);
  });
}
