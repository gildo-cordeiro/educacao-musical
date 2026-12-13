import 'package:escola_musica/utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show ClientException;
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Widget _app(Widget Function(BuildContext) build) => MaterialApp(
  home: Scaffold(body: Builder(builder: build)),
);

void main() {
  testWidgets('showError offers a retry when there is no connection', (tester) async {
    var retries = 0;
    await tester.pumpWidget(
      _app(
        (context) => TextButton(
          onPressed: () => showError(context, ClientException('offline'), onRetry: () => retries++),
          child: const Text('salvar'),
        ),
      ),
    );
    await tester.tap(find.text('salvar'));
    await tester.pumpAndSettle();

    expect(find.text(noConnectionMessage), findsOneWidget);
    await tester.tap(find.text('Tentar de novo'));
    expect(retries, 1);
  });

  testWidgets('showError offers no retry for other errors', (tester) async {
    await tester.pumpWidget(
      _app(
        (context) => TextButton(
          onPressed: () => showError(
            context,
            const PostgrestException(message: 'x', code: '42501'),
            onRetry: () {},
          ),
          child: const Text('salvar'),
        ),
      ),
    );
    await tester.tap(find.text('salvar'));
    await tester.pump();

    expect(find.text('Você não tem permissão para fazer isso.'), findsOneWidget);
    expect(find.text('Tentar de novo'), findsNothing);
  });

  testWidgets('LoadError says there is no connection and retries', (tester) async {
    var retries = 0;
    await tester.pumpWidget(_app((_) => LoadError(error: ClientException('offline'), onRetry: () => retries++)));

    expect(find.text(noConnectionMessage), findsOneWidget);
    await tester.tap(find.text('Tentar de novo'));
    expect(retries, 1);
  });

  testWidgets('LoadError shows the generic message for other errors', (tester) async {
    await tester.pumpWidget(_app((_) => LoadError(error: StateError('boom'), onRetry: () {})));
    expect(find.text(loadErrorMessage), findsOneWidget);
  });
}
