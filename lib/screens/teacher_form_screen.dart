import 'package:material_ui/material_ui.dart';

import '../formatters.dart';
import '../main.dart';
import '../utils.dart';
import 'invite_code_dialog.dart';

class TeacherFormScreen extends StatefulWidget {
  const TeacherFormScreen({
    super.key,
    this.teacher,
    required this.instruments,
    this.email,
    this.invitePending = false,
  });
  final Map<String, dynamic>? teacher;
  final List instruments;
  final String? email;
  final bool invitePending;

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
  // Set by the first successful save, so retrying after a failed invite doesn't create the teacher twice.
  late int? _teacherId = widget.teacher?['id'];
  bool _saving = false;

  bool get _isEditing => widget.teacher != null;

  bool get _emailChanged =>
      _email.text.trim().toLowerCase() != (widget.email ?? '').toLowerCase();

  // The Edge Function creates the login (or reuses an existing one), links it to the teacher and
  // returns a one-time code for the owner to send; no code when the login already has a password.
  Future<void> _invite(int teacherId, String email) async {
    final response = await supabase.functions
        .invoke('invite-teacher', body: {'teacher_id': teacherId, 'email': email});
    final code = (response.data as Map)['code'] as String?;
    if (!mounted) return;
    if (code == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$email já tinha login no app e foi ligado ao professor.')),
      );
      return;
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => InviteCodeDialog(
        name: _name.text.trim(),
        email: email,
        phone: emptyToNull(_phone.text),
        code: code,
      ),
    );
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      _teacherId = await supabase.rpc<int>('save_teacher', params: {
        'p_id': _teacherId,
        'p_name': _name.text.trim(),
        'p_phone': emptyToNull(_phone.text),
        'p_pix_key': emptyToNull(_pixKey.text),
        'p_payout_percentage': parseDecimal(_payoutPercentage.text),
        'p_active': _active,
        'p_instrument_ids': _instrumentIds.toList(),
        'p_email': null,
      });
      final email = emptyToNull(_email.text);
      if (email != null && _emailChanged) {
        await _invite(_teacherId!, email);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _resendInvite() async {
    setState(() => _saving = true);
    try {
      await _invite(_teacherId!, widget.email!);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? get _emailHelp {
    if (widget.email == null || _emailChanged) {
      return 'Ao salvar, você recebe um código de convite para mandar ao professor pelo WhatsApp';
    }
    return widget.invitePending ? 'Convite ainda não aceito' : 'Já entra no app com este e-mail';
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
              final n = parseDecimal(v);
              return (n == null || n < 0 || n > 100) ? 'Informe um valor entre 0 e 100' : null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _email,
            decoration: InputDecoration(labelText: 'E-mail para entrar no app', helperText: _emailHelp),
            keyboardType: TextInputType.emailAddress,
            onChanged: (_) => setState(() {}),
            validator: (v) {
              final text = v?.trim() ?? '';
              if (text.isEmpty) return widget.email == null ? null : 'O professor já tem login; informe o e-mail';
              return isValidEmail(text) ? null : 'Informe um e-mail válido';
            },
          ),
          if (widget.invitePending && !_emailChanged)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _saving ? null : _resendInvite,
                icon: const Icon(Icons.forward_to_inbox),
                label: const Text('Gerar novo convite'),
              ),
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
