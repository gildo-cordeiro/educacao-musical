import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'api/active_role.dart';
import 'api/api_client.dart';
import 'api/session_token.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/set_password_screen.dart';
import 'theme.dart';

const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabasePublishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
const apiUrl = String.fromEnvironment('API_URL');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Same layout on every Android version: older ones aren't edge to edge by default.
  // On the web the page's own meta tags style the browser bars (web/index.html).
  if (!kIsWeb) {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(appSystemUiStyle);
  }
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
    authOptions: FlutterAuthClientOptions(authFlowType: kIsWeb ? AuthFlowType.implicit : AuthFlowType.pkce),
  );
  supabase.auth.onAuthStateChange.listen(
    (state) {
      if (state.event == AuthChangeEvent.passwordRecovery) recoveringPassword.value = true;
      if (state.event == AuthChangeEvent.signedOut) {
        recoveringPassword.value = false;
        schoolAccent.value = null;
      }
    },
    onError: (Object e) => debugPrint('auth: $e'),
  );
  runApp(const MusicSchoolApp());
}

SupabaseClient get supabase => Supabase.instance.client;

final recoveringPassword = ValueNotifier(false);

final schoolAccent = ValueNotifier<Color?>(null);

final api = ApiClient(baseUrl: Uri.parse(apiUrl), accessToken: supabaseAccessToken);

final activeRole = ActiveRole(api: api, supabase: supabase);

class MusicSchoolApp extends StatelessWidget {
  const MusicSchoolApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Color?>(
      valueListenable: schoolAccent,
      builder: (context, accent, _) => MaterialApp(
        title: 'Educação Musical',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(accent),
        home: const AuthGate(),
      ),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: supabase.auth.onAuthStateChange,
      builder: (context, _) {
        if (supabase.auth.currentSession == null) return const LoginScreen();
        return ValueListenableBuilder<bool>(
          valueListenable: recoveringPassword,
          builder: (context, recovering, _) =>
              recovering || supabase.auth.currentUser?.userMetadata?['needs_password'] == true
                  ? const SetPasswordScreen()
                  : const HomeScreen(),
        );
      },
    );
  }
}
