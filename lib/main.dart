import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'telas/tela_inicial.dart';
import 'telas/tela_login.dart';

// Os valores vêm do arquivo config.json (veja o README).
const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabasePublishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, publishableKey: supabasePublishableKey);
  runApp(const EscolaMusicaApp());
}

/// Atalho para acessar o Supabase em qualquer tela.
SupabaseClient get supabase => Supabase.instance.client;

class EscolaMusicaApp extends StatelessWidget {
  const EscolaMusicaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Escola de Música',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.deepPurple, useMaterial3: true),
      home: const PortaDeEntrada(),
    );
  }
}

/// Mostra o login ou a tela inicial, conforme a pessoa esteja logada.
class PortaDeEntrada extends StatelessWidget {
  const PortaDeEntrada({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: supabase.auth.onAuthStateChange,
      builder: (context, _) {
        final logado = supabase.auth.currentSession != null;
        return logado ? const TelaInicial() : const TelaLogin();
      },
    );
  }
}
