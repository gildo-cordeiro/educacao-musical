import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../main.dart';
import '../utils.dart';

// Shown to a teacher who opened the invite link and has no password yet.
class SetPasswordScreen extends StatefulWidget {
  const SetPasswordScreen({super.key, required this.email});
  final String email;

  @override
  State<SetPasswordScreen> createState() => _SetPasswordScreenState();
}

class _SetPasswordScreenState extends State<SetPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _saving = false;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      // AuthGate shows the home screen once needs_password is false.
      await supabase.auth.updateUser(
        UserAttributes(password: _password.text, data: {'needs_password': false}),
      );
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Criar senha'),
        actions: [
          IconButton(
            tooltip: 'Sair',
            icon: const Icon(Icons.logout),
            onPressed: () => supabase.auth.signOut(),
          ),
        ],
      ),
      body: Form(
        key: _form,
        child: AutofillGroup(child: ListView(padding: const EdgeInsets.all(16), children: [
          Text('Bem-vindo! Crie a senha que você vai usar para entrar no app com o e-mail ${widget.email}.'),
          const SizedBox(height: 16),
          TextFormField(
            controller: _password,
            obscureText: true,
            autofillHints: const [AutofillHints.newPassword],
            decoration: const InputDecoration(labelText: 'Senha'),
            validator: (v) => (v == null || v.length < 6) ? 'Use pelo menos 6 caracteres' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _confirmation,
            obscureText: true,
            autofillHints: const [AutofillHints.newPassword],
            decoration: const InputDecoration(labelText: 'Repita a senha'),
            validator: (v) => v != _password.text ? 'As senhas não são iguais' : null,
            onFieldSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.lock),
            label: Text(_saving ? 'Salvando…' : 'Salvar senha'),
          ),
        ])),
      ),
    );
  }
}
