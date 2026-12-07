import 'package:escola_musica/domain/push_prompt.dart';
import 'package:escola_musica/screens/notifications_card.dart';
import 'package:escola_musica/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pump(WidgetTester tester, PushPrompt prompt, Future<bool> Function() enable) async {
    await tester.pumpWidget(MaterialApp(
      theme: appTheme,
      home: Scaffold(body: NotificationsCard(load: () async => prompt, enable: enable)),
    ));
    await tester.pump();
  }

  testWidgets('turns notifications on and hides itself', (tester) async {
    var asked = 0;
    await pump(tester, PushPrompt.enable, () async {
      asked++;
      return true;
    });
    expect(find.text('Avisos de mensalidades e repasses'), findsOneWidget);
    await tester.tap(find.text('Ativar avisos'));
    await tester.pump();
    expect(asked, 1);
    expect(find.text('Avisos de mensalidades e repasses'), findsNothing);
    expect(find.textContaining('todo dia às 8h'), findsOneWidget);
  });

  testWidgets('a refusal shows where to turn them on later', (tester) async {
    await pump(tester, PushPrompt.enable, () async => false);
    await tester.tap(find.text('Ativar avisos'));
    await tester.pump();
    expect(find.text('Avisos bloqueados'), findsOneWidget);
    expect(find.text('Ativar avisos'), findsNothing);
  });

  testWidgets('in a Safari tab, explains how to add the app to the home screen', (tester) async {
    await pump(tester, PushPrompt.addToHomeScreen, () async => true);
    expect(find.textContaining('Adicionar à Tela de Início'), findsOneWidget);
    expect(find.text('Ativar avisos'), findsNothing);
  });

  testWidgets('shows nothing when hidden', (tester) async {
    await pump(tester, PushPrompt.hidden, () async => true);
    expect(find.byType(Card), findsNothing);
  });
}
