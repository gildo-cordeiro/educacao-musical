import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../main.dart';
import '../utils.dart';
import 'password_field.dart';

typedef SignUp = Future<bool> Function(String name, String email, String password);

Future<bool> signUpWithSupabase(String name, String email, String password) async {
  final response = await supabase.auth.signUp(email: email, password: password, data: {'name': name});
  return response.session != null;
}

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key, this.signUp = signUpWithSupabase});

  final SignUp signUp;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _confirmEmail = false;
  String? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final signedIn = await widget.signUp(_name.text.trim(), _email.text.trim().toLowerCase(), _password.text);
      if (!mounted) return;
      if (signedIn) {
        Navigator.of(context).pop();
      } else {
        setState(() => _confirmEmail = true);
      }
    } on AuthRetryableFetchException {
      if (mounted) setState(() => _error = noConnectionMessage);
    } on AuthException catch (e) {
      if (mounted) {
        setState(() => _error = e.statusCode == '429'
            ? 'Muitas tentativas. Espere alguns minutos e tente de novo.'
            : e is AuthWeakPasswordException
            ? 'Senha fraca: use pelo menos 6 caracteres.'
            : 'Não foi possível criar o login. Confira os dados ou entre, se você já tem login.');
      }
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Criar minha escola')),
      body: _confirmEmail
          ? ListView(padding: const EdgeInsets.all(24), children: [
              Text('Enviamos um link de confirmação para ${_email.text.trim()}. Toque no link do e-mail e depois '
                  'entre no app com seu e-mail e senha para criar a escola. Veja também o spam.'),
            ])
          : Form(
              key: _form,
              child: AutofillGroup(
                child: ListView(padding: const EdgeInsets.all(24), children: [
                  const Text('Primeiro criamos o seu login. Na próxima tela você dá o nome da escola.'),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    autofillHints: const [AutofillHints.name],
                    decoration: const InputDecoration(labelText: 'Seu nome'),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe seu nome' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(labelText: 'E-mail'),
                    validator: (v) => (v == null || !v.contains('@')) ? 'Informe um e-mail válido' : null,
                  ),
                  const SizedBox(height: 12),
                  PasswordField(
                    controller: _password,
                    label: 'Senha',
                    autofillHints: const [AutofillHints.newPassword],
                    validator: (v) => (v == null || v.length < 6) ? 'Use pelo menos 6 caracteres' : null,
                    onSubmitted: (_) => _submit(),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: scheme.error)),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _loading ? null : _submit,
                    child: _loading
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Criar login'),
                  ),
                ]),
              ),
            ),
    );
  }
}
