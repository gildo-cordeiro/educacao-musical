import 'package:escola_musica/domain/home.dart';
import 'package:escola_musica/formatters.dart';
import 'package:escola_musica/screens/home_summary.dart';
import 'package:escola_musica/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

HomeSummary _summary({
  bool owner = true,
  int overdue = 3,
  int dueToday = 2,
  bool attention = true,
  bool lessons = true,
  bool trial = true,
}) => HomeSummary.fromApi({
  'money': owner
      ? {
          'overdue': {'count': overdue, 'total': 540},
          'dueToday': {'count': dueToday, 'total': 360},
          'payoutsToPay': {'count': 4, 'total': 1180},
        }
      : null,
  'attention': owner && attention
      ? [
          {
            'kind': 'overdue_invoice',
            'title': 'Marina Costa',
            'detail': 'Mensalidade de dezembro',
            'dueDate': '2026-12-10',
            'daysLate': 20,
            'amount': 270,
          },
          {
            'kind': 'payout',
            'title': 'Repasse de Rodrigo',
            'detail': 'Dezembro',
            'dueDate': null,
            'daysLate': 0,
            'amount': 135,
          },
        ]
      : [],
  'lessons': lessons
      ? [
          {'id': 7, 'startTime': '18:00:00', 'roomName': 'Sala 2', 'teacherName': 'Rodrigo', 'students': 2},
        ]
      : [],
  'trials': trial
      ? [
          {'id': 3, 'name': 'Paulo Lima', 'time': '15:00:00', 'instrumentName': 'Violão', 'teacherName': 'Rodrigo'},
        ]
      : [],
});

void main() {
  Future<List<String>> pump(WidgetTester tester, HomeSummary summary, {bool isOwner = true}) async {
    final taps = <String>[];
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: HomeSummaryView(
              load: () async => summary,
              isOwner: isOwner,
              onOpenInvoices: () => taps.add('invoices'),
              onOpenPayouts: () => taps.add('payouts'),
              onOpenTrials: () => taps.add('trials'),
              onOpenAgenda: () => taps.add('agenda'),
              onOpenLesson: (id) async => taps.add('lesson $id'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return taps;
  }

  testWidgets('owner sees the alert, the numbers, what needs attention and today', (tester) async {
    await pump(tester, _summary());
    expect(find.text('3 mensalidades atrasadas e 2 vencem hoje.'), findsOneWidget);
    expect(find.text('Atrasadas'), findsOneWidget);
    expect(find.text(formatCurrency(540)), findsOneWidget);
    expect(find.text('Repasses a pagar'), findsOneWidget);
    expect(find.text('Precisa de atenção'), findsOneWidget);
    expect(find.text('Marina Costa'), findsOneWidget);
    expect(find.text('20 dias'), findsOneWidget);
    expect(find.text('Hoje'), findsOneWidget);
    expect(find.text('15h'), findsOneWidget);
    expect(find.text('Aula experimental'), findsOneWidget);
    expect(find.text('Agendada'), findsOneWidget);
    expect(find.text('Aula, 2 alunos'), findsOneWidget);
    expect(find.text('Sala 2 · Rodrigo'), findsOneWidget);
    expect(find.text('Ver agenda completa'), findsOneWidget);
  });

  testWidgets('teacher sees only the lessons of the day, nothing about money', (tester) async {
    await pump(tester, _summary(owner: false), isOwner: false);
    expect(find.text('Aulas hoje'), findsOneWidget);
    expect(find.text('Atrasadas'), findsNothing);
    expect(find.text('Repasses a pagar'), findsNothing);
    expect(find.text('Precisa de atenção'), findsNothing);
    expect(find.text('Ver mensalidades'), findsNothing);
    expect(find.text('Sala 2'), findsOneWidget);
    expect(find.text('Ver minha agenda'), findsOneWidget);
  });

  testWidgets('the trial class line only shows when there is one', (tester) async {
    await pump(tester, _summary(trial: false));
    expect(find.textContaining('experimental'), findsNothing);
  });

  testWidgets('without trouble or classes the empty cards say so, and no alert shows', (tester) async {
    await pump(tester, _summary(overdue: 0, dueToday: 0, attention: false, lessons: false, trial: false));
    expect(find.text('Ver mensalidades'), findsNothing);
    expect(find.text('Tudo em dia'), findsOneWidget);
    expect(find.text('Nenhuma aula hoje'), findsOneWidget);
    expect(find.text('Abrir agenda'), findsOneWidget);
  });

  testWidgets('the one trial class says "1 aula experimental" and opens the interested list', (tester) async {
    final taps = await pump(tester, _summary());
    await tester.tap(find.text('1 aula experimental'));
    expect(taps, ['trials']);
  });

  testWidgets('taps lead to invoices, payouts, the agenda and the lesson record', (tester) async {
    final taps = await pump(tester, _summary());
    await tester.tap(find.text('Ver mensalidades'));
    await tester.tap(find.text('Marina Costa'));
    await tester.tap(find.text('Repasse de Rodrigo'));
    await tester.tap(find.text('Ver agenda completa'));
    await tester.tap(find.text('Aula, 2 alunos'));
    await tester.pumpAndSettle();
    expect(taps, ['invoices', 'invoices', 'payouts', 'agenda', 'lesson 7']);
  });

  testWidgets('a failed load offers to try again', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: Scaffold(
          body: HomeSummaryView(
            load: () async {
              calls++;
              if (calls == 1) throw Exception('falhou');
              return _summary(owner: false);
            },
            isOwner: false,
            onOpenInvoices: () {},
            onOpenPayouts: () {},
            onOpenTrials: () {},
            onOpenAgenda: () {},
            onOpenLesson: (_) async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tentar de novo'), findsOneWidget);
    await tester.tap(find.text('Tentar de novo'));
    await tester.pumpAndSettle();
    expect(find.text('Aulas hoje'), findsOneWidget);
  });
}
