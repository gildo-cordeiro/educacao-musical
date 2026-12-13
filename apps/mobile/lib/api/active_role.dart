import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'api_client.dart';

const roleHeader = 'X-Role';

class ActiveRole {
  ActiveRole({required this.api, required this.supabase, SharedPreferencesAsync? preferences})
      : _preferences = preferences ?? SharedPreferencesAsync();

  final ApiClient api;
  final SupabaseClient supabase;
  final SharedPreferencesAsync _preferences;

  String _key(String userId) => 'active_role_$userId';

  Future<String?> saved(String userId) => _preferences.getString(_key(userId));

  void use(String? role) {
    api.role = role;
    final headers = Map<String, String>.of(supabase.headers)..remove(roleHeader);
    if (role != null) headers[roleHeader] = role;
    supabase.headers = headers;
  }

  Future<void> choose(String userId, String role) async {
    use(role);
    await _preferences.setString(_key(userId), role);
  }
}
