import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/set_password_screen.dart';
import 'theme.dart';
import 'utils.dart';

const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabasePublishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
    // A teacher's invite link comes back with the session in the URL (implicit flow): admin
    // invites can't use PKCE, and a PKCE client ignores such links. Password login is unaffected.
    authOptions: const FlutterAuthClientOptions(authFlowType: AuthFlowType.implicit),
  );
  runApp(const MusicSchoolApp());
}

SupabaseClient get supabase => Supabase.instance.client;

class MusicSchoolApp extends StatelessWidget {
  const MusicSchoolApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Educação Musical',
      debugShowCheckedModeBanner: false,
      theme: appTheme,
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: supabase.auth.onAuthStateChange,
      builder: (context, snap) {
        if (supabase.auth.currentSession == null) {
          return LoginScreen(notice: isExpiredLinkError(snap.error) ? expiredLinkMessage : null);
        }
        // Set by the invite-teacher Edge Function; cleared when the teacher picks a password.
        final user = supabase.auth.currentUser!;
        return user.userMetadata?['needs_password'] == true
            ? SetPasswordScreen(email: user.email ?? '')
            : const HomeScreen();
      },
    );
  }
}
