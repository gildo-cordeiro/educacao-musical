import 'package:escola_musica/api/active_role.dart';
import 'package:escola_musica/api/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('sends the active role to the API, the database and the functions, never to the login', () {
    final supabase = SupabaseClient('https://example.supabase.co', 'publishable-key');
    final api = ApiClient(baseUrl: Uri.parse('https://api.example'), accessToken: ({bool refresh = false}) async => null);
    final authHeaders = Map.of(supabase.auth.headers);
    final role = ActiveRole(api: api, supabase: supabase);

    role.use('teacher');
    expect(api.role, 'teacher');
    expect(supabase.rest.headers[roleHeader], 'teacher');
    expect(supabase.functions.headers[roleHeader], 'teacher');
    expect(supabase.auth.headers, authHeaders);

    role.use(null);
    expect(api.role, isNull);
    expect(supabase.rest.headers.containsKey(roleHeader), isFalse);
    expect(supabase.functions.headers.containsKey(roleHeader), isFalse);
  });
}
