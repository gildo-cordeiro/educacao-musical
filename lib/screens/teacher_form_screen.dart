import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../utils.dart';

class TeacherFormScreen extends StatefulWidget {
  const TeacherFormScreen({super.key, this.teacher, required this.instruments, this.email});
  final Map<String, dynamic>? teacher;
  final List instruments;
  final String? email;

  @override
  State<TeacherFormScreen> createState() => _TeacherFormScreenState();
}

class _TeacherFormScreenState extends State<TeacherFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.teacher?['name']);
  late final _phone = TextEditingController(text: widget.teacher?['phone']);
  late final _pixKey = TextEditingController(text: widget.teacher?['pix_key']);
  late final _payoutPercentage =
      TextEditingController(text: (widget.teacher?['payout_percentage'] ?? 50).toString());
  late final _email = TextEditingController(text: widget.email);
  late bool _active = widget.teacher?['active'] ?? true;
  late final Set<int> _instrumentIds = {
    for (final ti in (widget.teacher?['teacher_instruments'] as List? ?? []))
      ti['instrument_id'] as int,
  };
  bool _saving = false;

  bool get _isEditing => widget.teacher != null;

  num? _parsePercentage(String? text) => num.tryParse((text ?? '').replaceAll(',', '.'));

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final data = {
        'name': _name.text.trim(),
        'phone': emptyToNull(_phone.text),
        'pix_key': emptyToNull(_pixKey.text),
        'payout_percentage': _parsePercentage(_payoutPercentage.text),
        'active': _active,
      };
      final int id;
      if (_isEditing) {
        id = widget.teacher!['id'];
        await supabase.from('teachers').update(data).eq('id', id);
      } else {
        id = (await supabase.from('teachers').insert(data).select('id').single())['id'];
      }

      await supabase.from('teacher_instruments').delete().eq('teacher_id', id);
      if (_instrumentIds.isNotEmpty) {
        await supabase.from('teacher_instruments').insert([
          for (final instrumentId in _instrumentIds)
            {'teacher_id': id, 'instrument_id': instrumentId},
        ]);
      }

      final email = _email.text.trim();
      if (email.isNotEmpty && email != widget.email) {
        await supabase.rpc('link_teacher_login', params: {'p_teacher_id': id, 'p_email': email});
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _pixKey, _payoutPercentage, _email]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Editar professor' : 'Novo professor')),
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
            controller: _phone,
            decoration: const InputDecoration(labelText: 'Telefone / WhatsApp'),
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _pixKey,
            decoration: const InputDecoration(labelText: 'Chave Pix'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _payoutPercentage,
            decoration: const InputDecoration(labelText: 'Repasse', suffixText: '%'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (v) {
              final n = _parsePercentage(v);
              return (n == null || n < 0 || n > 100) ? 'Informe um valor entre 0 e 100' : null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _email,
            decoration: const InputDecoration(
              labelText: 'E-mail de login no app',
              helperText: 'Crie o login antes no Supabase, em Authentication > Users',
            ),
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 24),
          Text('Instrumentos', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final i in widget.instruments)
              FilterChip(
                label: Text(i['name']),
                selected: _instrumentIds.contains(i['id']),
                onSelected: (selected) => setState(() =>
                    selected ? _instrumentIds.add(i['id']) : _instrumentIds.remove(i['id'])),
              ),
          ]),
          if (_isEditing)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Professor ativo'),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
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
