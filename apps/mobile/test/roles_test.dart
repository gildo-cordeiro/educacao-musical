import 'package:escola_musica/domain/roles.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('chooseRole', () {
    test('a login with one role uses it', () {
      expect(chooseRole(['teacher'], null), 'teacher');
      expect(chooseRole(['owner'], 'teacher'), 'owner');
    });

    test('a login with two roles uses the remembered one', () {
      expect(chooseRole(['owner', 'teacher'], 'teacher'), 'teacher');
    });

    test('with two roles and none remembered, or one no longer held, the login must pick', () {
      expect(chooseRole(['owner', 'teacher'], null), isNull);
      expect(chooseRole(['owner', 'teacher'], 'coordinator'), isNull);
    });

    test('a login with no role has none', () {
      expect(chooseRole([], 'owner'), isNull);
    });
  });

  test('roles are shown in Portuguese', () {
    expect(roleLabel('owner'), 'Administrador');
    expect(roleLabel('teacher'), 'Professor');
  });

  group('rolesOf', () {
    test('reads the roles of the profile', () {
      expect(rolesOf({'roles': ['owner', 'teacher'], 'role': null}), ['owner', 'teacher']);
    });

    test('falls back to the single role of an older API', () {
      expect(rolesOf({'role': 'owner'}), ['owner']);
      expect(rolesOf({}), isEmpty);
    });
  });
}
