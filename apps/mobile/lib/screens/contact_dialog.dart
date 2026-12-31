import 'package:material_ui/material_ui.dart';

import '../domain/contact.dart';
import '../formatters.dart';
import '../utils.dart';
import 'password_field.dart';

enum ContactKind { phone, email }

typedef SaveContact = Future<void> Function(String value, String currentPassword);

class ContactDialog extends StatefulWidget {
  const ContactDialog({super.key, required this.kind, required this.isLogin, required this.save, this.initial});

  final ContactKind kind;
  final bool isLogin;
  final String? initial;
  final SaveContact save;

  @override
  State<ContactDialog> createState() => _ContactDialogState();
}

class _ContactDialogState extends State<ContactDialog> {
  final _form = GlobalKey<FormState>();
  late final _value = TextEditingController(
    text: widget.kind == ContactKind.phone ? formatPhone(widget.initial ?? '') : widget.initial,
  );
  final _password = TextEditingController();
  bool _saving = false;
  String? _error;
  String? _sentTo;

  bool get _isPhone => widget.kind == ContactKind.phone;

  String get _hint {
    if (_isPhone) return 'É com este número que você entra. Se ele já for de outra pessoa, não dá para usar.';
    if (widget.isLogin) {
      return 'É com este e-mail que você entra. Mandamos um link para o endereço novo, e o login só muda '
          'depois que você tocar nele.';
    }
    return 'Usamos este e-mail para mandar o link de nova senha. Mandamos um link para confirmar.';
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final value = _value.text.trim();
    try {
      await widget.save(value, _password.text);
      if (!mounted) return;
      if (_isPhone) {
        Navigator.of(context).pop(true);
      } else {
        setState(() {
          _saving = false;
          _sentTo = value.toLowerCase();
        });
      }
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
    _value.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sentTo = _sentTo;
    if (sentTo != null) {
      return AlertDialog(
        title: const Text('Confira o seu e-mail'),
        content: Text(
          'Enviamos um link para $sentTo. Toque nele para confirmar.'
          '${widget.isLogin ? ' O seu login só muda depois dessa confirmação.' : ''}',
        ),
        actions: [FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Fechar'))],
      );
    }
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(_isPhone ? 'Mudar celular' : 'E-mail'),
      content: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _value,
                autofocus: true,
                keyboardType: _isPhone ? TextInputType.phone : TextInputType.emailAddress,
                inputFormatters: _isPhone ? phoneInputFormatters : null,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: _isPhone ? 'Novo celular com DDD' : 'E-mail',
                  helperText: _hint,
                  helperMaxLines: 4,
                ),
                validator: _isPhone ? phoneProblem : emailProblem,
              ),
              const SizedBox(height: 12),
              PasswordField(
                controller: _password,
                label: 'Sua senha atual',
                autofillHints: const [AutofillHints.password],
                validator: (v) => (v == null || v.isEmpty) ? 'Digite a sua senha atual' : null,
                onSubmitted: (_) => _submit(),
              ),
              if (_error != null) ...[const SizedBox(height: 12), Text(_error!, style: TextStyle(color: scheme.error))],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Salvando…' : (_isPhone ? 'Salvar' : 'Enviar link')),
        ),
      ],
    );
  }
}
