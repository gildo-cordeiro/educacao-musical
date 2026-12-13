import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/phone.dart';
import '../formatters.dart';
import '../main.dart';
import '../utils.dart';

const phoneResetHelp =
    'Quem entra com o celular recebe o código do administrador da escola. Peça a ele um código para nova senha '
    '(em Professores, no seu cadastro). Depois toque em "Recebi um convite" na tela de entrada e digite o código.';

const emailResetOnWebHelp =
    'Para trocar a senha de um login por e-mail, abra o app no navegador (educacao-musical.pages.dev) e toque em '
    '"Esqueci a senha" por lá.';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.login = '', this.isWeb = kIsWeb});

  final String login;
  final bool isWeb;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final _login = TextEditingController(text: widget.login);
  String? _sentTo;
  bool _loading = false;
  String? _error;

  bool get _isPhone => isTeacherLoginEmail(loginEmail(_login.text));

  Future<void> _send() async {
    final email = _login.text.trim().toLowerCase();
    if (!email.contains('@') || isTeacherLoginEmail(email)) {
      setState(() => _error = 'Informe o e-mail do seu login.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await supabase.auth.resetPasswordForEmail(email, redirectTo: Uri.base.origin);
      if (mounted) setState(() => _sentTo = email);
    } on AuthRetryableFetchException {
      if (mounted) setState(() => _error = 'Não foi possível enviar. Verifique a internet.');
    } on AuthException catch (e) {
      if (mounted) {
        setState(() => _error = e.statusCode == '429'
            ? 'Muitos pedidos. Espere uma hora e tente de novo.'
            : 'Não foi possível enviar o e-mail. Confira o endereço e tente de novo.');
      }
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
      body: ListView(padding: const EdgeInsets.all(24), children: [
        if (_sentTo != null)
          Text('Enviamos um link para $_sentTo. Toque no link do e-mail para criar a nova senha; ele abre o app no '
              'navegador. Pode levar alguns minutos para chegar; veja também o spam.')
        else ...[
          TextField(
            controller: _login,
            keyboardType: TextInputType.emailAddress,
            inputFormatters: [LoginInputFormatter()],
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'E-mail ou celular'),
            onChanged: (_) => setState(() => _error = null),
          ),
          const SizedBox(height: 16),
          if (_isPhone)
            const Text(phoneResetHelp)
          else if (!widget.isWeb)
            const Text(emailResetOnWebHelp)
          else ...[
            const Text('Enviaremos um link para o seu e-mail. Com ele você cria uma nova senha.'),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _loading ? null : _send,
              child: const Text('Enviar link'),
            ),
          ],
        ],
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: TextStyle(color: scheme.error)),
        ],
      ]),
    );
  }
}
