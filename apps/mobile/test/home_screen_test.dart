import 'dart:typed_data';

import 'package:escola_musica/screens/home_screen.dart';
import 'package:escola_musica/screens/school_logo.dart';
import 'package:escola_musica/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _open(BuildContext _) => const SizedBox();

const _items = [
  MenuItem(Icons.people, 'Alunos', _open),
  MenuItem(Icons.payments, 'Repasses aos professores'),
  MenuItem(Icons.today, 'Minhas aulas de hoje'),
  MenuItem(Icons.settings, 'Instrumentos, salas e planos', _open),
];

void main() {
  for (final scale in [1.0, 1.3]) {
    testWidgets('menu tiles fit on a 360 dp phone at text scale $scale', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: appTheme,
        home: MediaQuery(
          data: MediaQueryData(size: const Size(360, 800), textScaler: TextScaler.linear(scale)),
          child: const Scaffold(
            body: Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: MenuGrid(items: _items),
            ),
          ),
        ),
      ));
      expect(tester.takeException(), isNull);
      expect(find.text('Em construção'), findsNWidgets(2));
    });
  }

  Future<void> pumpHeader(WidgetTester tester, String? name, void Function(String?) onEditName,
      {VoidCallback? onOpenProfile}) async {
    await tester.pumpWidget(MaterialApp(
      theme: appTheme,
      home: Scaffold(
        body: HomeHeader(name: name, isOwner: true, onEditName: onEditName, onOpenProfile: onOpenProfile ?? () {}, onSignOut: () {}),
      ),
    ));
  }

  testWidgets('greets by name and opens the profile', (tester) async {
    var opened = false;
    await pumpHeader(tester, 'Gildo', (_) {}, onOpenProfile: () => opened = true);
    expect(find.text('Olá, Gildo'), findsOneWidget);
    expect(find.text('Informe seu nome'), findsNothing);
    await tester.tap(find.byTooltip('Meu perfil'));
    expect(opened, isTrue);
  });

  testWidgets("shows today's date under the greeting", (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: appTheme,
      home: Scaffold(
        body: HomeHeader(name: 'Gildo', isOwner: true, today: DateTime(2026, 12, 30), onEditName: (_) {}, onOpenProfile: () {}, onSignOut: () {}),
      ),
    ));
    expect(find.text('Quarta-feira, 30 de dezembro.'), findsOneWidget);
  });

  testWidgets('without a name, asks for one', (tester) async {
    var asked = false;
    await pumpHeader(tester, null, (_) => asked = true);
    expect(find.text('Olá!'), findsOneWidget);
    await tester.tap(find.text('Informe seu nome'));
    expect(asked, isTrue);
  });

  testWidgets('offers to switch role only to a login with more than one', (tester) async {
    var switched = false;
    await tester.pumpWidget(MaterialApp(
      theme: appTheme,
      home: Scaffold(
        body: HomeHeader(
            name: 'Gildo', isOwner: true, onEditName: (_) {}, onOpenProfile: () {}, onSignOut: () {}, onSwitchRole: () => switched = true),
      ),
    ));
    await tester.tap(find.byTooltip('Trocar perfil'));
    expect(switched, isTrue);

    await pumpHeader(tester, 'Gildo', (_) {});
    expect(find.byTooltip('Trocar perfil'), findsNothing);
  });

  testWidgets('shows the school logo next to its name only when it has one', (tester) async {
    Future<void> pump(Uint8List? logo) => tester.pumpWidget(MaterialApp(
          theme: appTheme,
          home: Scaffold(
            body: HomeHeader(
              name: 'Gildo',
              isOwner: true,
              schoolName: 'Escola Nova',
              logo: logo,
              onEditName: (_) {},
              onOpenProfile: () {},
              onSignOut: () {},
            ),
          ),
        ));
    await pump(null);
    expect(find.byType(SchoolLogo), findsNothing);
    await pump(Uint8List.fromList([1, 2, 3]));
    expect(find.byType(SchoolLogo), findsOneWidget);
    expect(find.text('Escola Nova'), findsOneWidget);
  });
}
