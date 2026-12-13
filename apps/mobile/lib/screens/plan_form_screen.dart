import 'package:material_ui/material_ui.dart';

import '../formatters.dart';
import '../main.dart';
import '../utils.dart';
import 'delete_button.dart';

class PlanFormScreen extends StatefulWidget {
  const PlanFormScreen({super.key, this.plan});
  final Map<String, dynamic>? plan;

  @override
  State<PlanFormScreen> createState() => _PlanFormScreenState();
}

class _PlanFormScreenState extends State<PlanFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.plan?['name']);
  late final _classesPerWeek =
      TextEditingController(text: (widget.plan?['classes_per_week'] ?? 1).toString());
  late final _drumsPrice = _priceController('drums_price');
  late final _standardPrice = _priceController('standard_price');
  bool _saving = false;

  TextEditingController _priceController(String column) {
    final value = widget.plan?[column] as num?;
    return TextEditingController(text: value == null ? '' : formatDecimalInput(value));
  }

  String? _validatePrice(String? v) {
    final n = parseDecimal(v);
    if (n == null || n <= 0) return 'Informe um valor maior que zero';
    return null;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final row = {
        'name': _name.text.trim(),
        'classes_per_week': int.parse(_classesPerWeek.text.trim()),
        'drums_price': parseDecimal(_drumsPrice.text),
        'standard_price': parseDecimal(_standardPrice.text),
      };
      final id = widget.plan?['id'];
      if (id == null) {
        await supabase.from('plans').insert(row);
      } else {
        await supabase.from('plans').update(row).eq('id', id);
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
    for (final c in [_name, _classesPerWeek, _drumsPrice, _standardPrice]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.plan == null ? 'Novo plano' : 'Editar plano'),
        actions: [
          if (widget.plan != null)
            DeleteButton(
              what: 'o plano ${widget.plan!['name']}',
              delete: deleteRow('plans', widget.plan!['id']),
              inUseMessage: 'Este plano está em uso em matrículas e não pode ser excluído.',
            ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Nome *'),
            textCapitalization: TextCapitalization.words,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o nome' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _classesPerWeek,
            decoration: const InputDecoration(labelText: 'Aulas por semana *'),
            keyboardType: TextInputType.number,
            inputFormatters: digitsOnlyFormatters,
            validator: (v) {
              final n = int.tryParse((v ?? '').trim());
              return (n == null || n < 1 || n > 7) ? 'Informe um número de 1 a 7' : null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _drumsPrice,
            decoration: const InputDecoration(labelText: 'Mensalidade para bateria *', prefixText: r'R$ '),
            keyboardType: TextInputType.number,
            inputFormatters: moneyInputFormatters,
            validator: _validatePrice,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _standardPrice,
            decoration: const InputDecoration(
              labelText: 'Mensalidade para os demais instrumentos *',
              prefixText: r'R$ ',
            ),
            keyboardType: TextInputType.number,
            inputFormatters: moneyInputFormatters,
            validator: _validatePrice,
          ),
          const SizedBox(height: 16),
          const Text('Mudar o preço vale só para matrículas novas. '
              'As matrículas e mensalidades que já existem continuam com o valor antigo.'),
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
