import 'package:escola_musica/domain/contact.dart';
import 'package:escola_musica/screens/email_notice_card.dart';
import 'package:escola_musica/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pumpCard(WidgetTester tester, ProfileEmail email, {VoidCallback? onOpenProfile}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: Scaffold(
          body: EmailNoticeCard(onOpenProfile: onOpenProfile ?? () {}, load: () async => email),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('asks a phone login without e-mail to register one', (tester) async {
    var opened = false;
    await pumpCard(
      tester,
      const ProfileEmail(email: null, confirmed: false, viaPhone: true),
      onOpenProfile: () => opened = true,
    );
    expect(find.text('Cadastre um e-mail para poder recuperar a sua senha'), findsOneWidget);
    await tester.tap(find.text('Cadastrar e-mail'));
    expect(opened, isTrue);
  });

  testWidgets('reminds to confirm an e-mail that was not confirmed', (tester) async {
    await pumpCard(tester, const ProfileEmail(email: 'ana@exemplo.com', confirmed: false, viaPhone: true));
    expect(find.text('Falta confirmar o seu e-mail'), findsOneWidget);
  });

  testWidgets('stays out of the way for an e-mail login and for a confirmed e-mail', (tester) async {
    await pumpCard(tester, const ProfileEmail(email: 'ana@exemplo.com', confirmed: true, viaPhone: true));
    expect(find.byType(Card), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await pumpCard(tester, const ProfileEmail(email: 'ana@exemplo.com', confirmed: false, viaPhone: false));
    expect(find.byType(Card), findsNothing);
  });

  testWidgets('hides after "Agora não" and remembers it', (tester) async {
    await pumpCard(tester, const ProfileEmail(email: null, confirmed: false, viaPhone: true));
    await tester.tap(find.text('Agora não'));
    await tester.pumpAndSettle();
    expect(find.byType(Card), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await pumpCard(tester, const ProfileEmail(email: null, confirmed: false, viaPhone: true));
    expect(find.byType(Card), findsNothing);
  });
}
