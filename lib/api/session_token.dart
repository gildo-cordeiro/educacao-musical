import 'package:supabase_flutter/supabase_flutter.dart';

Future<String?> supabaseAccessToken({bool refresh = false}) async {
  final auth = Supabase.instance.client.auth;
  var session = auth.currentSession;
  if (session == null) return null;
  if (refresh || session.isExpired) session = (await auth.refreshSession()).session;
  return session?.accessToken;
}
