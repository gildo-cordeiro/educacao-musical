import 'package:material_ui/material_ui.dart';

import '../api/profile_api.dart' as profile_api;
import '../domain/contact.dart';
import '../formatters.dart';
import '../utils.dart';

const noEmailHelp =
    'Sem e-mail cadastrado? Peça ao administrador da escola um código para nova senha (em Professores) e toque em '
    '"Recebi um convite" na tela de entrada.';

const resetSentMessage =
    'Se este login tiver um e-mail cadastrado, o link para criar uma nova senha já está a caminho. Ele vale 1 hora e '
    'só funciona uma vez. Veja também o spam.';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.login = '', this.send = profile_api.requestPasswordReset});

  final String login;
  final Future<void> Function(String login) send;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final _login = TextEditingController(text: widget.login);
  bool _sent = false;
  bool _loading = false;
  String? _error;

  Future<void> _send() async {
    final problem = loginProblem(_login.text);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.send(_login.text);
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _login.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Esqueci a senha')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (_sent) ...[
            Text('Confira o seu e-mail', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            const Text(resetSentMessage),
            const SizedBox(height: 24),
            OutlinedButton(onPressed: () => setState(() => _sent = false), child: const Text('Enviar de novo')),
            const SizedBox(height: 8),
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Voltar para entrar')),
          ] else ...[
            const Text(
              'Digite o e-mail ou o celular do seu login. Vamos mandar um link para você criar uma nova senha.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _login,
              keyboardType: TextInputType.emailAddress,
              inputFormatters: [LoginInputFormatter()],
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'E-mail ou celular'),
              onChanged: (_) => setState(() => _error = null),
            ),
            if (_error != null) ...[const SizedBox(height: 12), Text(_error!, style: TextStyle(color: scheme.error))],
            const SizedBox(height: 24),
            FilledButton(onPressed: _loading ? null : _send, child: Text(_loading ? 'Enviando…' : 'Enviar link')),
            const SizedBox(height: 16),
            const Text(noEmailHelp),
          ],
        ],
      ),
    );
  }
}
