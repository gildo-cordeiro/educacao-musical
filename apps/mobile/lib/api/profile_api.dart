import 'package:flutter/foundation.dart' show debugPrint;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../api/api_client.dart';
import '../domain/contact.dart';
import '../domain/phone.dart';
import '../main.dart';

Future<void> saveMyName(String name) async {
  await api.putJson('/profile/name', {'name': name});
}

Future<void> requestPasswordReset(String login) async {
  await api.postJson('/password-reset/request', {'login': login.trim()});
}

Future<ProfileEmail> loadProfileEmail() async => ProfileEmail.fromJson(await api.getJson('/profile/email'));

Future<void> savePhone(String phone, String currentPassword) async {
  await api.putJson('/profile/phone', {'phone': phone, 'currentPassword': currentPassword});
  try {
    await supabase.auth.refreshSession();
  } on AuthException catch (e) {
    debugPrint('refresh after phone change: $e');
  }
}

Future<void> saveEmail(String email, String currentPassword) async {
  await api.putJson('/profile/email', {'email': email, 'currentPassword': currentPassword});
}

Future<void> changePassword(String currentPassword, String newPassword) async {
  final login = supabase.auth.currentUser?.email;
  if (login == null) throw const ApiException(401);
  try {
    await supabase.auth.signInWithPassword(email: login, password: currentPassword);
  } on AuthApiException catch (e) {
    if (e.statusCode == '400' || e.code == 'invalid_credentials') throw const WrongPassword();
    rethrow;
  }
  await supabase.auth.updateUser(UserAttributes(password: newPassword));
}

String? loginOfCurrentUser() => supabase.auth.currentUser?.email;

bool currentLoginIsPhone() => isTeacherLoginEmail(loginOfCurrentUser());
