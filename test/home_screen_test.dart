import 'package:escola_musica/screens/home_screen.dart';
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
}
