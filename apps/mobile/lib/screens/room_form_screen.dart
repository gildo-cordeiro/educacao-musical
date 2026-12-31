import 'package:material_ui/material_ui.dart';

import '../api/catalog_api.dart';
import '../utils.dart';
import 'delete_button.dart';

class RoomFormScreen extends StatefulWidget {
  const RoomFormScreen({super.key, this.room});
  final Map<String, dynamic>? room;

  @override
  State<RoomFormScreen> createState() => _RoomFormScreenState();
}

class _RoomFormScreenState extends State<RoomFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.room?['name']);
  bool _saving = false;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await saveRoom(widget.room?['id'], name: _name.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showError(context, e, onRetry: _save);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.room == null ? 'Nova sala' : 'Editar sala'),
        actions: [
          if (widget.room != null)
            DeleteButton(
              what: 'a sala ${widget.room!['name']}',
              delete: () => deleteRoom(widget.room!['id']),
              inUseMessage: 'Esta sala está em uso em horários ou aulas e não pode ser excluída.',
            ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Nome *'),
            textCapitalization: TextCapitalization.sentences,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o nome' : null,
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.save),
            label: Text(_saving ? 'Salvando…' : 'Salvar'),
          ),
        ]),
      ),
    );
  }
}
