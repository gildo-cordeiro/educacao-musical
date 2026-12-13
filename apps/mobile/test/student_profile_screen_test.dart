import 'package:escola_musica/formatters.dart';
import 'package:escola_musica/screens/student_profile_screen.dart';
import 'package:escola_musica/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fixtures/student_profile.dart';

void main() {
  Future<void> pump(WidgetTester tester, StudentProfile profile, {required bool isOwner}) async {
    tester.view.physicalSize = const Size(360, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: appTheme,
      home: Scaffold(body: StudentProfileView(profile: profile, isOwner: isOwner)),
    ));
  }

  testWidgets('the owner sees contact, enrollments, attendance and monthly fees', (tester) async {
    await pump(tester, studentProfile(), isOwner: true);
    expect(tester.takeException(), isNull);
    expect(find.text('Bia Souza'), findsOneWidget);
    expect(find.text('Sem telefone'), findsOneWidget);
    expect(find.text('Carla Souza'), findsOneWidget);
    expect(find.text('123.456.789-00'), findsOneWidget);
    expect(find.text('TDAH: prefere aulas curtas'), findsOneWidget);
    expect(find.text('Teclado · Comfort'), findsOneWidget);
    expect(find.text('Encerrada'), findsOneWidget);
    expect(find.textContaining('Segunda 14:30, Quarta 14:00'), findsNWidgets(2));
    expect(find.textContaining('${formatCurrency(120)} · vence dia 10'), findsNWidgets(2));
    expect(find.text('3 presença(s) · 1 falta(s)'), findsOneWidget);
    expect(find.text('16/11/2026 · Presente'), findsOneWidget);
    expect(find.text('Com Ana\nEscala de dó maior'), findsOneWidget);
    expect(find.text('Reposição com Ana'), findsOneWidget);
    expect(find.textContaining('Escala de dó maior'), findsOneWidget);
    expect(find.text('Mensalidades'), findsOneWidget);
    expect(find.text('1 atrasada(s), total de ${formatCurrency(120)}'), findsOneWidget);
  });

  testWidgets('a teacher sees no money and no CPF', (tester) async {
    await pump(tester, studentProfile(withInvoices: false), isOwner: false);
    expect(tester.takeException(), isNull);
    expect(find.text('Mensalidades'), findsNothing);
    expect(find.textContaining('R\$'), findsNothing);
    expect(find.text('123.456.789-00'), findsNothing);
    expect(find.text('TDAH: prefere aulas curtas'), findsOneWidget);
  });

  testWidgets('a student with no history yet', (tester) async {
    final profile = StudentProfile(
      student: {'id': 2, 'name': 'Caio', 'active': false},
      enrollments: const [],
      attendance: const [],
      invoices: const [],
    );
    await pump(tester, profile, isOwner: true);
    expect(tester.takeException(), isNull);
    expect(find.text('Inativo'), findsOneWidget);
    expect(find.text('Responsável'), findsNothing);
    expect(find.text('Necessidades específicas'), findsNothing);
    expect(find.text('Nenhuma matrícula.'), findsOneWidget);
    expect(find.text('Nenhuma aula registrada.'), findsOneWidget);
    expect(find.text('Nenhuma mensalidade.'), findsOneWidget);
  });
}
