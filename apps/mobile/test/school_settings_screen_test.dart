import 'package:escola_musica/screens/school_settings_screen.dart';
import 'package:escola_musica/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const settings = {
    'name': 'Educação Musical',
    'cnpj': null,
    'city': 'Natal',
    'phone': '84999990000',
    'pixKey': 'escola@pix.com',
    'defaultPayoutPercentage': 40,
  };

  Future<void> pumpScreen(WidgetTester tester, SaveSchoolSettings save) async {
    await tester.pumpWidget(MaterialApp(
      theme: appTheme,
      home: SchoolSettingsScreen(load: () async => settings, save: save),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the saved settings and asks for a missing CNPJ', (tester) async {
    var calls = 0;
    await pumpScreen(tester, (_) async => {'calls': calls++});
    expect(find.text('Educação Musical'), findsOneWidget);
    expect(find.text('(84) 99999-0000'), findsOneWidget);
    expect(find.text('40'), findsOneWidget);
    await tester.tap(find.text('Salvar'));
    await tester.pump();
    expect(find.text('Informe um CNPJ válido'), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets('saves the settings with digits only', (tester) async {
    Map<String, dynamic>? sent;
    await pumpScreen(tester, (s) async => sent = s);
    await tester.enterText(find.widgetWithText(TextFormField, 'CNPJ da escola'), '11222333000181');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(sent, {
      'name': 'Educação Musical',
      'cnpj': '11.222.333/0001-81',
      'city': 'Natal',
      'phone': '84999990000',
      'pixKey': 'escola@pix.com',
      'defaultPayoutPercentage': 40,
    });
  });

  testWidgets('the default payout must be between 0 and 100', (tester) async {
    await pumpScreen(tester, (_) async => {});
    await tester.enterText(find.widgetWithText(TextFormField, 'Repasse padrão para novos professores'), '150');
    await tester.tap(find.text('Salvar'));
    await tester.pump();
    expect(find.text('Informe um valor entre 0 e 100'), findsOneWidget);
  });
}
