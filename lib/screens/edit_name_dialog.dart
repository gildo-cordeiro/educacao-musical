import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../utils.dart';

Future<void> _saveMyName(String name) => supabase.rpc('set_my_name', params: {'p_name': name});

/// Pops with the saved name.
class EditNameDialog extends StatefulWidget {
  const EditNameDialog({super.key, this.initialName, this.save = _saveMyName});
  final String? initialName;
  final Future<void> Function(String name) save;

  @override
  State<EditNameDialog> createState() => _EditNameDialogState();
}

class _EditNameDialogState extends State<EditNameDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initialName);
  bool _saving = false;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final name = _name.text.trim();
    try {
      await widget.save(name);
      if (mounted) Navigator.of(context).pop(name);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showError(context, e, onRetry: _submit);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Como você quer ser chamado?'),
      content: Form(
        key: _form,
        child: TextFormField(
          controller: _name,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          maxLength: 60,
          decoration: const InputDecoration(labelText: 'Seu nome'),
          validator: (v) => emptyToNull(v ?? '') == null ? 'Informe seu nome' : null,
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}
