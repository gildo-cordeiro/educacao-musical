import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';

class ActiveRole {
  ActiveRole({required this.api});

  final ApiClient api;
  late final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  String _key(String userId) => 'active_role_$userId';

  Future<String?> saved(String userId) => _preferences.getString(_key(userId));

  void use(String? role) {
    api.role = role;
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
