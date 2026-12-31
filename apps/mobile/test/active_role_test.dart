import 'package:escola_musica/api/active_role.dart';
import 'package:escola_musica/api/api_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sends the active role to the API until it is cleared', () {
    final api = ApiClient(baseUrl: Uri.parse('https://api.example'), accessToken: ({bool refresh = false}) async => null);
    final role = ActiveRole(api: api);

    role.use('teacher');
    expect(api.role, 'teacher');

    role.use(null);
    expect(api.role, isNull);
  });
}
