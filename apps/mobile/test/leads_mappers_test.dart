import 'package:escola_musica/api/leads_mappers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an API lead keeps its ids, trial time and the names the list shows', () {
    final lead = leadFromApi({
      'id': 7,
      'name': 'Duda',
      'phone': '84999990000',
      'instrumentId': 2,
      'instrumentName': 'Violão',
      'teacherId': 11,
      'teacherName': 'Beto',
      'trialClassAt': '2027-03-12T17:30:00Z',
      'status': 'scheduled',
      'studentId': null,
    });

    expect(lead['instrument_id'], 2);
    expect(lead['teacher_id'], 11);
    expect(lead['instrument'], {'name': 'Violão'});
    expect(lead['teacher'], {'name': 'Beto'});
    expect(DateTime.parse(lead['trial_class_at']).toUtc(), DateTime.utc(2027, 3, 12, 17, 30));
    expect(lead['student_id'], isNull);
  });

  test('a lead without instrument or teacher has no names', () {
    final lead = leadFromApi({
      'id': 8,
      'name': 'Ana',
      'phone': null,
      'instrumentId': null,
      'instrumentName': null,
      'teacherId': null,
      'teacherName': null,
      'trialClassAt': null,
      'status': 'enrolled',
      'studentId': 3,
    });

    expect(lead['instrument'], isNull);
    expect(lead['teacher'], isNull);
    expect(lead['student_id'], 3);
  });
}
