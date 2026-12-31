import 'package:material_ui/material_ui.dart';

import '../domain/contact.dart';
import '../utils.dart';
import 'password_field.dart';

class ChangePasswordDialog extends StatefulWidget {
  const ChangePasswordDialog({super.key, required this.save});

  final Future<void> Function(String currentPassword, String newPassword) save;

  @override
  State<ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<ChangePasswordDialog> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirmation = TextEditingController();
  bool _saving = false;
  String? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.save(_current.text, _next.text);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e is WrongPassword ? wrongPasswordMessage : friendlyError(e);
      });
    }
  }

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Mudar senha'),
      content: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PasswordField(
                controller: _current,
                label: 'Senha atual',
                autofillHints: const [AutofillHints.password],
                validator: (v) => (v == null || v.isEmpty) ? 'Digite a sua senha atual' : null,
              ),
              const SizedBox(height: 12),
              PasswordField(
                controller: _next,
                label: 'Senha nova',
                autofillHints: const [AutofillHints.newPassword],
                validator: passwordProblem,
              ),
              const SizedBox(height: 12),
              PasswordField(
                controller: _confirmation,
                label: 'Repita a senha nova',
                autofillHints: const [AutofillHints.newPassword],
                validator: (v) => v != _next.text ? 'As senhas não são iguais' : null,
                onSubmitted: (_) => _submit(),
              ),
              if (_error != null) ...[const SizedBox(height: 12), Text(_error!, style: TextStyle(color: scheme.error))],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
        FilledButton(onPressed: _saving ? null : _submit, child: Text(_saving ? 'Salvando…' : 'Salvar senha')),
      ],
    );
  }
}
