import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/home_screen.dart';
import 'screens/login_screen.dart';

// Values come from config.json (see docs/how-to-run.md).
const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabasePublishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, publishableKey: supabasePublishableKey);
  runApp(const MusicSchoolApp());
}

/// Shortcut to the Supabase client, usable from any screen.
SupabaseClient get supabase => Supabase.instance.client;

class MusicSchoolApp extends StatelessWidget {
  const MusicSchoolApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Escola de Música',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.deepPurple, useMaterial3: true),
      home: const AuthGate(),
    );
  }
}

/// Shows the login screen or the home screen, depending on whether someone is logged in.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: supabase.auth.onAuthStateChange,
      builder: (context, _) {
        final loggedIn = supabase.auth.currentSession != null;
        return loggedIn ? const HomeScreen() : const LoginScreen();
      },
    );
  }
}
