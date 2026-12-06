import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../main.dart';
import '../utils.dart';

const invalidCodeMessage = 'Código inválido ou vencido. Confira o e-mail ou peça um novo convite à escola.';

// The teacher types the code the owner sent by WhatsApp; signing in with it leads to SetPasswordScreen.
class AcceptInviteScreen extends StatefulWidget {
  const AcceptInviteScreen({super.key});

  @override
  State<AcceptInviteScreen> createState() => _AcceptInviteScreenState();
}

class _AcceptInviteScreenState extends State<AcceptInviteScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _code = TextEditingController();
  bool _loading = false;
  String? _error;

  // The code is an invite for a new login, or a recovery for a teacher who used an invite but never
  // created the password; the message doesn't say which, so both are tried. A wrong type uses nothing up.
  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final email = _email.text.trim().toLowerCase();
    final code = _code.text.trim();
    try {
      try {
        await supabase.auth.verifyOTP(email: email, token: code, type: OtpType.invite);
      } on AuthException {
        await supabase.auth.verifyOTP(email: email, token: code, type: OtpType.recovery);
      }
      if (mounted) Navigator.of(context).pop();
    } on AuthException {
      if (mounted) setState(() => _error = invalidCodeMessage);
    } catch (_) {
      if (mounted) setState(() => _error = 'Não foi possível entrar. Verifique a internet.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recebi um convite')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Digite o seu e-mail e o código que a escola mandou para você.'),
          const SizedBox(height: 16),
          TextFormField(
            controller: _email,
            decoration: const InputDecoration(labelText: 'E-mail'),
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            validator: (v) => isValidEmail(v ?? '') ? null : 'Informe um e-mail válido',
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _code,
            decoration: const InputDecoration(labelText: 'Código do convite'),
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            validator: (v) =>
                RegExp(r'^\d{6,10}$').hasMatch(v?.trim() ?? '') ? null : 'Digite o código, só com números',
            onFieldSubmitted: (_) => _submit(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _loading ? null : _submit,
            child: Text(_loading ? 'Entrando…' : 'Entrar'),
          ),
        ]),
      ),
    );
  }
}
