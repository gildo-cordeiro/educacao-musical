import 'package:escola_musica/api/teachers_mappers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an API teacher keeps its instruments, login e-mail and pending invite', () {
    final teacher = teacherFromApi({
      'id': 5,
      'name': 'Ana',
      'phone': '84 99999-0000',
      'pixKey': 'ana@pix',
      'payoutPercentage': 50,
      'active': true,
      'hasLogin': true,
      'loginEmail': '84999990000@tel.invalid',
      'invitePending': true,
      'instruments': [
        {'id': 1, 'name': 'Bateria'},
        {'id': 2, 'name': 'Violão'},
      ],
    });

    expect(teacher['pix_key'], 'ana@pix');
    expect(teacher['payout_percentage'], 50);
    expect(teacher['login_email'], '84999990000@tel.invalid');
    expect(teacher['invite_pending'], true);
    expect(teacher['teacher_instruments'], [
      {'instrument_id': 1},
      {'instrument_id': 2},
    ]);
  });

  test('a teacher without a login has no e-mail and no pending invite', () {
    final teacher = teacherFromApi({
      'id': 6,
      'name': 'Beto',
      'active': false,
      'loginEmail': null,
      'invitePending': false,
      'instruments': <Object>[],
    });

    expect(teacher['login_email'], isNull);
    expect(teacher['invite_pending'], false);
    expect(teacher['teacher_instruments'], isEmpty);
  });
}
