import 'package:escola_musica/domain/access.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the owner can do everything and owns every teacher\'s work', () {
    final access = Access.fromProfile({'teacherId': null, 'permissions': <String>[]}, 'owner');

    expect(access.can('slots_manage'), isTrue);
    expect(access.can('anything'), isTrue);
    expect(access.ownTeacherId, isNull);
  });

  test('a teacher can do what the profile lists, as their own teacher', () {
    final access = Access.fromProfile(
      {'teacherId': 4, 'name': 'Ana', 'permissions': ['attendance_record', 'lessons_move_own']},
      'teacher',
    );

    expect(access.can('attendance_record'), isTrue);
    expect(access.can('slots_manage'), isFalse);
    expect(access.ownTeacherId, 4);
    expect(access.name, 'Ana');
  });

  test('a teacher without a teacher record owns nothing, instead of everything', () {
    final access = Access.fromProfile({'teacherId': null, 'permissions': <String>[]}, 'teacher');

    expect(access.ownTeacherId, -1);
  });
}
