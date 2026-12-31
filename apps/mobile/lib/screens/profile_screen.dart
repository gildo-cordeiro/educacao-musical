import 'package:material_ui/material_ui.dart';

import '../api/profile_api.dart' as profile_api;
import '../domain/contact.dart';
import '../domain/phone.dart';
import '../formatters.dart';
import '../utils.dart';
import 'change_password_dialog.dart';
import 'contact_dialog.dart';
import 'edit_name_dialog.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.name,
    required this.roleLine,
    required this.login,
    this.loadEmail = profile_api.loadProfileEmail,
    this.saveName = profile_api.saveMyName,
    this.savePhone = profile_api.savePhone,
    this.saveEmail = profile_api.saveEmail,
    this.changePassword = profile_api.changePassword,
    this.currentLogin = profile_api.loginOfCurrentUser,
    this.onNameChanged,
  });

  final String? name;
  final String roleLine;
  final String login;
  final Future<ProfileEmail> Function() loadEmail;
  final Future<void> Function(String name) saveName;
  final SaveContact savePhone;
  final SaveContact saveEmail;
  final Future<void> Function(String currentPassword, String newPassword) changePassword;
  final String? Function() currentLogin;
  final ValueChanged<String>? onNameChanged;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late String? _name = widget.name;
  late String _login = widget.login;
  late Future<ProfileEmail> _email = widget.loadEmail();

  bool get _phoneLogin => isTeacherLoginEmail(_login);

  void _reloadEmail() {
    setState(() {
      _email = widget.loadEmail();
    });
  }

  Future<void> _editName() async {
    final saved = await showDialog<String>(
      context: context,
      builder: (_) => EditNameDialog(initialName: _name, save: widget.saveName),
    );
    if (saved == null || !mounted) return;
    setState(() => _name = saved);
    widget.onNameChanged?.call(saved);
  }

  Future<void> _editPhone() async {
    final done = await showDialog<bool>(
      context: context,
      builder: (_) => ContactDialog(
        kind: ContactKind.phone,
        isLogin: true,
        initial: _login.split('@').first,
        save: widget.savePhone,
      ),
    );
    if (done != true || !mounted) return;
    setState(() => _login = widget.currentLogin() ?? _login);
    _reloadEmail();
  }

  Future<void> _editEmail(String? current) async {
    final done = await showDialog<bool>(
      context: context,
      builder: (_) =>
          ContactDialog(kind: ContactKind.email, isLogin: !_phoneLogin, initial: current, save: widget.saveEmail),
    );
    if (done == true && mounted) _reloadEmail();
  }

  Future<void> _editPassword() async {
    final done = await showDialog<bool>(
      context: context,
      builder: (_) => ChangePasswordDialog(save: widget.changePassword),
    );
    if (done == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Senha alterada.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Meu perfil')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(widget.roleLine, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 16),
          const _SectionTitle('Meus dados'),
          _ProfileRow(label: 'Nome', value: Text(_name ?? 'Sem nome'), onChange: _editName),
          if (_phoneLogin) ...[
            const SizedBox(height: 8),
            _ProfileRow(
              label: 'Celular',
              note: 'É o seu login.',
              value: Text(formatPhone(_login.split('@').first)),
              onChange: _editPhone,
            ),
          ],
          const SizedBox(height: 8),
          if (_phoneLogin)
            FutureBuilder<ProfileEmail>(
              future: _email,
              builder: (context, snap) {
                if (snap.hasError) return LoadError(error: snap.error, onRetry: _reloadEmail);
                final data = snap.data;
                if (data == null) {
                  return const Center(
                    child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()),
                  );
                }
                final email = data.email;
                return _ProfileRow(
                  label: 'E-mail',
                  note: 'Usamos para mandar o link de nova senha.',
                  value: Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(email ?? 'Nenhum e-mail cadastrado'),
                      if (email != null)
                        Chip(
                          label: Text(data.confirmed ? 'Confirmado' : 'Falta confirmar'),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                  changeLabel: email == null ? 'Cadastrar' : 'Mudar',
                  onChange: () => _editEmail(email),
                );
              },
            )
          else
            _ProfileRow(
              label: 'E-mail',
              note: 'É o seu login.',
              value: Text(_login),
              onChange: () => _editEmail(_login),
            ),
          const SizedBox(height: 16),
          const _SectionTitle('Senha'),
          _ProfileRow(label: 'Senha', value: const Text('••••••••'), onChange: _editPassword),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant, letterSpacing: 1.2),
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.label,
    required this.value,
    required this.onChange,
    this.note,
    this.changeLabel = 'Mudar',
  });

  final String label;
  final Widget value;
  final String? note;
  final String changeLabel;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  DefaultTextStyle.merge(style: theme.textTheme.bodyLarge, child: value),
                  if (note != null)
                    Text(note!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
            TextButton(onPressed: onChange, child: Text(changeLabel)),
          ],
        ),
      ),
    );
  }
}
