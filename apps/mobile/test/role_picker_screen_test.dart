import 'package:escola_musica/screens/role_picker_screen.dart';
import 'package:escola_musica/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('lists the roles in Portuguese and returns the one picked', (tester) async {
    String? picked;
    var signedOut = false;
    await tester.pumpWidget(MaterialApp(
      theme: appTheme,
      home: RolePickerScreen(
        roles: const ['owner', 'teacher'],
        onPick: (role) => picked = role,
        onSignOut: () => signedOut = true,
      ),
    ));

    expect(find.text('Com qual perfil você quer entrar?'), findsOneWidget);
    expect(find.text('Administrador'), findsOneWidget);
    expect(find.text('Professor'), findsOneWidget);

    await tester.tap(find.text('Professor'));
    expect(picked, 'teacher');

    await tester.tap(find.text('Sair'));
    expect(signedOut, isTrue);
  });
}
