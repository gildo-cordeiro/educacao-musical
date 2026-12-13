import 'dart:typed_data';

import 'package:escola_musica/main.dart';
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

  Future<void> pumpScreen(
    WidgetTester tester,
    SaveSchoolSettings save, {
    Uint8List? logo,
    PickLogo? pickLogo,
    SaveLogo? saveLogo,
    RemoveLogo? removeLogo,
  }) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: appTheme,
      home: SchoolSettingsScreen(
        load: () async => settings,
        save: save,
        loadLogo: () async => logo,
        pickLogo: pickLogo ?? () async => null,
        saveLogo: saveLogo ?? (_, _) async {},
        removeLogo: removeLogo ?? () async {},
      ),
    ));
    await tester.pumpAndSettle();
  }

  final png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);

  testWidgets('sends the chosen logo with its type', (tester) async {
    String? sentType;
    await pumpScreen(tester, (_) async => {}, pickLogo: () async => png, saveLogo: (_, type) async => sentType = type);
    expect(find.text('Escolher logo'), findsOneWidget);
    await tester.tap(find.text('Escolher logo'));
    await tester.pumpAndSettle();
    expect(sentType, 'image/png');
  });

  testWidgets('refuses a file that is not a supported image', (tester) async {
    var saved = false;
    await pumpScreen(tester, (_) async => {},
        pickLogo: () async => Uint8List.fromList([1, 2, 3]), saveLogo: (_, _) async => saved = true);
    await tester.tap(find.text('Escolher logo'));
    await tester.pumpAndSettle();
    expect(saved, isFalse);
    expect(find.text('Use um logo em PNG, JPEG ou WebP.'), findsOneWidget);
  });

  testWidgets('refuses a logo above 256 KB', (tester) async {
    var saved = false;
    final big = Uint8List(300 * 1024)..setAll(0, png);
    await pumpScreen(tester, (_) async => {}, pickLogo: () async => big, saveLogo: (_, _) async => saved = true);
    await tester.tap(find.text('Escolher logo'));
    await tester.pumpAndSettle();
    expect(saved, isFalse);
    expect(find.textContaining('até 256 KB'), findsOneWidget);
  });

  testWidgets('removes the current logo', (tester) async {
    var removed = false;
    await pumpScreen(tester, (_) async => {}, logo: png, removeLogo: () async => removed = true);
    expect(find.text('Trocar logo'), findsOneWidget);
    await tester.tap(find.text('Remover'));
    await tester.pumpAndSettle();
    expect(removed, isTrue);
    expect(find.text('Escolher logo'), findsOneWidget);
  });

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
      'accentColor': '#F5B21B',
    });
  });

  testWidgets('sends the chosen accent color', (tester) async {
    Map<String, dynamic>? sent;
    await pumpScreen(tester, (s) async => sent = s);
    await tester.tap(find.bySemanticsLabel('Cor #42A5F5'));
    await tester.enterText(find.widgetWithText(TextFormField, 'CNPJ da escola'), '11222333000181');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(sent?['accentColor'], '#42A5F5');
    expect(schoolAccent.value, const Color(0xFF42A5F5));
  });

  testWidgets('the default payout must be between 0 and 100', (tester) async {
    await pumpScreen(tester, (_) async => {});
    await tester.enterText(find.widgetWithText(TextFormField, 'Repasse padrão para novos professores'), '150');
    await tester.tap(find.text('Salvar'));
    await tester.pump();
    expect(find.text('Informe um valor entre 0 e 100'), findsOneWidget);
  });
}
