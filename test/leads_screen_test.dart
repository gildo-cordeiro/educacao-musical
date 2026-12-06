import 'package:escola_musica/screens/leads_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2027, 3, 10, 15);
  Map<String, dynamic> lead(String name, String status, DateTime? at) => {
        'name': name,
        'status': status,
        'trial_class_at': at?.toUtc().toIso8601String(),
      };

  test('upcomingTrials keeps scheduled classes from today on, soonest first', () {
    final leads = [
      lead('Later', 'scheduled', DateTime(2027, 3, 20, 9)),
      lead('This morning', 'scheduled', DateTime(2027, 3, 10, 8)),
      lead('Yesterday', 'scheduled', DateTime(2027, 3, 9, 18)),
      lead('Attended', 'attended', DateTime(2027, 3, 12, 9)),
      lead('No date', 'scheduled', null),
    ];
    expect(upcomingTrials(leads, now).map((l) => l['name']), ['This morning', 'Later']);
  });

  test('trialConfirmationMessage names the instrument, day and time', () {
    final message = trialConfirmationMessage({
      ...lead('Ana', 'scheduled', DateTime(2027, 3, 12, 14, 30)),
      'instrument': {'name': 'Violão'},
    });
    expect(message, contains('Olá, Ana!'));
    expect(message, contains('de Violão no dia 12/03/2027 às 14:30. Podemos'));
  });

  test('trialConfirmationMessage works without instrument or date', () {
    expect(trialConfirmationMessage(lead('Ana', 'scheduled', null)),
        'Olá, Ana! Aqui é da escola de música. Confirmando sua aula experimental. Podemos confirmar?');
  });
}
