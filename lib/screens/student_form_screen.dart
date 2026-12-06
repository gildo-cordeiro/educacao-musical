import 'package:material_ui/material_ui.dart';

import '../main.dart';
import 'students_screen.dart';

/// Form to add or edit a student (and their guardian, for minors).
class StudentFormScreen extends StatefulWidget {
  const StudentFormScreen({super.key, this.student});
  final Map<String, dynamic>? student;

  @override
  State<StudentFormScreen> createState() => _StudentFormScreenState();
}

class _StudentFormScreenState extends State<StudentFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _instagram = TextEditingController();
  final _specialNeeds = TextEditingController();
  final _guardianName = TextEditingController();
  final _guardianPhone = TextEditingController();
  final _guardianCpf = TextEditingController();
  DateTime? _birthDate;
  bool _active = true;
  bool _saving = false;

  bool get _isEditing => widget.student != null;
  bool get _isMinor => _birthDate != null && ageFrom(_birthDate!) < 18;

  @override
  void initState() {
    super.initState();
    final a = widget.student;
    if (a != null) {
      _name.text = a['name'] ?? '';
      _phone.text = a['phone'] ?? '';
      _instagram.text = a['instagram'] ?? '';
      _specialNeeds.text = a['special_needs'] ?? '';
      _active = a['active'] ?? true;
      if (a['birth_date'] != null) _birthDate = DateTime.parse(a['birth_date']);
      final g = a['guardian'];
      if (g != null) {
        _guardianName.text = g['name'] ?? '';
        _guardianPhone.text = g['phone'] ?? '';
        _guardianCpf.text = g['cpf'] ?? '';
      }
    }
  }

  String? _emptyToNull(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _pickBirthDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(DateTime.now().year - 12),
      firstDate: DateTime(1920),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _birthDate = picked);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      // 1) Guardian: only saved when a name is filled in
      int? guardianId = widget.student?['guardian_id'];
      final guardian = {
        'name': _guardianName.text.trim(),
        'phone': _emptyToNull(_guardianPhone),
        'cpf': _emptyToNull(_guardianCpf),
      };
      if (_guardianName.text.trim().isNotEmpty) {
        if (guardianId == null) {
          final created = await supabase.from('guardians').insert(guardian).select('id').single();
          guardianId = created['id'];
        } else {
          await supabase.from('guardians').update(guardian).eq('id', guardianId);
        }
      }

      // 2) Student
      final data = {
        'name': _name.text.trim(),
        'birth_date': _birthDate?.toIso8601String().substring(0, 10),
        'phone': _emptyToNull(_phone),
        'instagram': _emptyToNull(_instagram),
        'special_needs': _emptyToNull(_specialNeeds),
        'guardian_id': guardianId,
        'active': _active,
      };
      if (_isEditing) {
        await supabase.from('students').update(data).eq('id', widget.student!['id']);
      } else {
        await supabase.from('students').insert(data);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro ao salvar: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Editar aluno' : 'Novo aluno')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Nome completo *'),
              textCapitalization: TextCapitalization.words,
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o nome' : null,
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.cake),
              title: Text(_birthDate == null
                  ? 'Data de nascimento'
                  : '${dateFormat.format(_birthDate!)} (${ageFrom(_birthDate!)} anos)'),
              trailing: const Icon(Icons.edit_calendar),
              onTap: _pickBirthDate,
            ),
            TextFormField(
              controller: _phone,
              decoration: const InputDecoration(labelText: 'Telefone / WhatsApp'),
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _instagram,
              decoration: const InputDecoration(labelText: 'Instagram', prefixText: '@'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _specialNeeds,
              decoration: const InputDecoration(
                labelText: 'Necessidades específicas',
                helperText: 'Visível só para o dono e o professor do aluno',
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 24),
            Text(_isMinor ? 'Responsável (obrigatório para menor de idade)' : 'Responsável (opcional)',
                style: Theme.of(context).textTheme.titleMedium),
            TextFormField(
              controller: _guardianName,
              decoration: const InputDecoration(labelText: 'Nome do responsável'),
              textCapitalization: TextCapitalization.words,
              validator: (v) => _isMinor && (v == null || v.trim().isEmpty)
                  ? 'Aluno menor de idade precisa de responsável'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _guardianPhone,
              decoration: const InputDecoration(labelText: 'Telefone do responsável'),
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _guardianCpf,
              decoration: const InputDecoration(labelText: 'CPF do responsável'),
              keyboardType: TextInputType.number,
            ),
            if (_isEditing) ...[
              const SizedBox(height: 16),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Aluno ativo'),
                subtitle: const Text('Desative quando o aluno sair da escola'),
                value: _active,
                onChanged: (v) => setState(() => _active = v),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save),
              label: Text(_saving ? 'Salvando…' : 'Salvar'),
            ),
          ],
        ),
      ),
    );
  }
}
