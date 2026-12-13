import 'package:material_ui/material_ui.dart';

import '../domain/cnpj.dart';
import '../formatters.dart';
import '../main.dart';
import '../utils.dart';

typedef CreateSchool = Future<void> Function(String name, String taxId);

Future<void> createSchoolWithApi(String name, String taxId) async {
  await api.postJson('/schools', {'name': name, 'taxId': taxId});
}

class CreateSchoolScreen extends StatefulWidget {
  const CreateSchoolScreen({
    super.key,
    required this.onCreated,
    required this.onSignOut,
    this.create = createSchoolWithApi,
  });

  final VoidCallback onCreated;
  final VoidCallback onSignOut;
  final CreateSchool create;

  @override
  State<CreateSchoolScreen> createState() => _CreateSchoolScreenState();
}

class _CreateSchoolScreenState extends State<CreateSchoolScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _taxId = TextEditingController();
  bool _saving = false;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.create(_name.text.trim(), _taxId.text);
      if (mounted) widget.onCreated();
    } catch (e) {
      if (mounted) showError(context, e, onRetry: _save);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _taxId.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Criar minha escola'),
        actions: [IconButton(tooltip: 'Sair', icon: const Icon(Icons.logout), onPressed: widget.onSignOut)],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Seu login ainda não está em uma escola. Crie a sua: você será o administrador e poderá '
              'cadastrar professores, alunos e planos.'),
          const SizedBox(height: 16),
          TextFormField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Nome da escola'),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o nome da escola' : null,
            onFieldSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _taxId,
            keyboardType: TextInputType.number,
            inputFormatters: cnpjInputFormatters,
            decoration: const InputDecoration(labelText: 'CNPJ da escola'),
            validator: (v) => (v == null || !isValidCnpj(v)) ? 'Informe um CNPJ válido' : null,
            onFieldSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Text('Criar escola'),
          ),
          const SizedBox(height: 16),
          const Text('Recebeu um convite de uma escola? Saia e toque em "Recebi um convite" na tela de entrada.'),
        ]),
      ),
    );
  }
}
