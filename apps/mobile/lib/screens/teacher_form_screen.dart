import 'package:material_ui/material_ui.dart';

import '../domain/phone.dart';
import '../formatters.dart';
import '../main.dart';
import '../utils.dart';
import 'invite_code_dialog.dart';
import 'school_settings_screen.dart';
import 'delete_button.dart';

class TeacherFormScreen extends StatefulWidget {
  const TeacherFormScreen({
    super.key,
    this.teacher,
    required this.instruments,
    this.loginEmail,
    this.invitePending = false,
    this.loadSchool = loadSchoolSettingsFromApi,
  });
  final Map<String, dynamic>? teacher;
  final List instruments;
  // The teacher's login (auth e-mail), made from their phone by teacherLoginEmail.
  final String? loginEmail;
  final bool invitePending;
  final LoadSchoolSettings loadSchool;

  @override
  State<TeacherFormScreen> createState() => _TeacherFormScreenState();
}

class _TeacherFormScreenState extends State<TeacherFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.teacher?['name']);
  late final _phone = TextEditingController(text: formatStoredPhone(widget.teacher?['phone']));
  late final _pixKey = TextEditingController(text: widget.teacher?['pix_key']);
  late final _payoutPercentage =
      TextEditingController(text: formatPercentInput(widget.teacher?['payout_percentage'] ?? 50));
  String? _schoolName;
  late bool _active = widget.teacher?['active'] ?? true;
  late final Set<int> _instrumentIds = {
    for (final ti in (widget.teacher?['teacher_instruments'] as List? ?? []))
      ti['instrument_id'] as int,
  };
  // Set by the first successful save, so retrying after a failed invite doesn't create the teacher twice.
  late int? _teacherId = widget.teacher?['id'];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadSchool();
  }

  Future<void> _loadSchool() async {
    try {
      final school = await widget.loadSchool();
      if (!mounted) return;
      _schoolName = school['name'] as String?;
      final percentage = school['defaultPayoutPercentage'];
      if (!_isEditing && percentage is num && _payoutPercentage.text == formatPercentInput(50)) {
        _payoutPercentage.text = formatPercentInput(percentage);
      }
    } catch (_) {
      // Without the school's settings the form falls back to 50% and a generic invite text.
    }
  }

  bool get _isEditing => widget.teacher != null;

  // A login made in the dashboard with a real e-mail, before phone logins, is left as it is.
  bool get _hasEmailLogin => widget.loginEmail != null && !isTeacherLoginEmail(widget.loginEmail);

  String? get _newLogin {
    if (_hasEmailLogin) return null;
    final login = teacherLoginEmail(_phone.text);
    return login == widget.loginEmail ? null : login;
  }

  // The Edge Function creates the login (or reuses an existing one), links it to the teacher and
  // returns a one-time code for the owner to send; no code when the login already has a password.
  Future<void> _invite(int teacherId, String email, {bool reset = false}) async {
    final response = await supabase.functions
        .invoke('invite-teacher', body: {'teacher_id': teacherId, 'email': email, if (reset) 'reset': true});
    final data = response.data as Map;
    final code = data['code'] as String?;
    if (!mounted) return;
    if (code == null) {
      final message = data['phone_changed'] == true
          ? 'Celular atualizado. O professor entra com o novo número e a mesma senha.'
          : 'Esse celular já tinha login no app e foi ligado ao professor.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      return;
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => InviteCodeDialog(
        name: _name.text.trim(),
        phone: emptyToNull(_phone.text),
        code: code,
        reset: reset,
        schoolName: _schoolName,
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
      final login = _newLogin;
      if (login != null) await _invite(_teacherId!, login);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showError(context, e, onRetry: _save);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _resendInvite() async {
    setState(() => _saving = true);
    try {
      await _invite(_teacherId!, widget.loginEmail!, reset: !widget.invitePending);
    } catch (e) {
      if (mounted) showError(context, e, onRetry: _resendInvite);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String get _phoneHelp {
    if (_hasEmailLogin) return 'Entra no app com o e-mail ${widget.loginEmail}';
    if (widget.loginEmail == null || _newLogin != null) {
      return 'É o login do professor. Ao salvar, você recebe um código de convite para mandar pelo WhatsApp';
    }
    return widget.invitePending ? 'Convite ainda não aceito' : 'Já entra no app com este celular';
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _pixKey, _payoutPercentage]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Editar professor' : 'Novo professor'),
        actions: [
          if (_isEditing)
            DeleteButton(
              what: 'o professor ${widget.teacher!['name']}',
              delete: deleteRow('teachers', widget.teacher!['id']),
              inUseMessage: 'Este professor tem matrículas, horários, aulas, repasses ou interessados e não pode ser excluído. '
                  'Marque como inativo.',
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
            controller: _phone,
            decoration: InputDecoration(labelText: 'Celular / WhatsApp', helperText: _phoneHelp, helperMaxLines: 2),
            keyboardType: TextInputType.phone,
            inputFormatters: phoneInputFormatters,
            onChanged: (_) => setState(() {}),
            validator: (v) {
              if ((v ?? '').trim().isEmpty) {
                return widget.loginEmail == null || _hasEmailLogin
                    ? null
                    : 'O professor entra no app com o celular; não deixe vazio';
              }
              return normalizePhone(v) == null ? 'Informe o celular com DDD' : null;
            },
          ),
          if (widget.loginEmail != null && _newLogin == null && !_hasEmailLogin)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _saving ? null : _resendInvite,
                icon: const Icon(Icons.forward_to_inbox),
                label: Text(widget.invitePending ? 'Gerar novo convite' : 'Gerar código para nova senha'),
              ),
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
            inputFormatters: [decimalInputFormatter()],
            validator: (v) {
              final n = parseDecimal(v);
              return (n == null || n < 0 || n > 100) ? 'Informe um valor entre 0 e 100' : null;
            },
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
