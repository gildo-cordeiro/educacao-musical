import 'package:escola_musica/api/api_client.dart';
import 'package:escola_musica/screens/student_form_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> open(WidgetTester tester, Widget form) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                Navigator.of(context)
                    .push(MaterialPageRoute<int>(builder: (_) => form)),
            child: const Text('Abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
  }

  testWidgets('saving again after the lead call failed reuses the student', (
    tester,
  ) async {
    final saved = <int?>[];
    var marks = 0;
    await open(
      tester,
      StudentFormScreen(
        lead: const {'id': 7, 'name': 'Duda', 'phone': null},
        save:
            (
              id, {
              required name,
              required birthDate,
              required phone,
              required instagram,
              required specialNeeds,
              required active,
              required guardian,
            }) async {
              saved.add(id);
              return 42;
            },
        markEnrolled: (leadId, studentId) async {
          marks++;
          if (marks == 1) throw const ApiException(500);
        },
      ),
    );

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(saved, [null, 42]);
    expect(marks, 2);
  });

  testWidgets('a guardian is sent only when the form has a guardian name', (
    tester,
  ) async {
    final guardians = <Object?>[];
    await open(
      tester,
      StudentFormScreen(
        student: const {'id': 3, 'name': 'Bia', 'active': true},
        save:
            (
              id, {
              required name,
              required birthDate,
              required phone,
              required instagram,
              required specialNeeds,
              required active,
              required guardian,
            }) async {
              guardians.add(guardian);
              return 3;
            },
      ),
    );

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(guardians, [null]);
  });
}
