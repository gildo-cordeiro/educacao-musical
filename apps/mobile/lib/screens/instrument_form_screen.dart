import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../utils.dart';
import 'delete_button.dart';

class InstrumentFormScreen extends StatefulWidget {
  const InstrumentFormScreen({super.key, this.instrument});
  final Map<String, dynamic>? instrument;

  @override
  State<InstrumentFormScreen> createState() => _InstrumentFormScreenState();
}

class _InstrumentFormScreenState extends State<InstrumentFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.instrument?['name']);
  late String _priceTier = widget.instrument?['price_tier'] ?? 'standard';
  bool _saving = false;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final row = {'name': _name.text.trim(), 'price_tier': _priceTier};
      final id = widget.instrument?['id'];
      if (id == null) {
        await supabase.from('instruments').insert(row);
      } else {
        await supabase.from('instruments').update(row).eq('id', id);
      }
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
        title: Text(widget.instrument == null ? 'Novo instrumento' : 'Editar instrumento'),
        actions: [
          if (widget.instrument != null)
            DeleteButton(
              what: 'o instrumento ${widget.instrument!['name']}',
              delete: deleteRow('instruments', widget.instrument!['id']),
              inUseMessage: 'Este instrumento está em uso em matrículas ou interessados e não pode ser excluído.',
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
          Text('Qual preço do plano usar', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'standard', label: Text('Preço padrão')),
              ButtonSegment(value: 'drums', label: Text('Preço de bateria')),
            ],
            selected: {_priceTier},
            onSelectionChanged: (s) => setState(() => _priceTier = s.first),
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
