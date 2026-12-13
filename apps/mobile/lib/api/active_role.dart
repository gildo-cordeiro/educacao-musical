import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'api_client.dart';

const roleHeader = 'X-Role';

class ActiveRole {
  ActiveRole({required this.api, required this.supabase});

  final ApiClient api;
  final SupabaseClient supabase;
  late final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  String _key(String userId) => 'active_role_$userId';

  Future<String?> saved(String userId) => _preferences.getString(_key(userId));

  void use(String? role) {
    api.role = role;
    for (final headers in [supabase.rest.headers, supabase.functions.headers]) {
      if (role == null) {
        headers.remove(roleHeader);
      } else {
        headers[roleHeader] = role;
      }
    }
  }

  Future<void> choose(String userId, String role) async {
    use(role);
    try {
      await _preferences.setString(_key(userId), role);
    } catch (_) {
      return;
    }
  }
}
