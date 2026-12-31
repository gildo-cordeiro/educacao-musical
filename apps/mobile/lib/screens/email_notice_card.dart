import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/profile_api.dart' as profile_api;
import '../domain/contact.dart';

const _dismissedKey = 'emailNoticeDismissedAt';

class EmailNoticeCard extends StatefulWidget {
  const EmailNoticeCard({
    super.key,
    required this.onOpenProfile,
    this.load = profile_api.loadProfileEmail,
    this.now = DateTime.now,
  });

  final VoidCallback onOpenProfile;
  final Future<ProfileEmail> Function() load;
  final DateTime Function() now;

  @override
  State<EmailNoticeCard> createState() => _EmailNoticeCardState();
}

class _EmailNoticeCardState extends State<EmailNoticeCard> {
  ProfileEmail? _email;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (isEmailNoticeDismissed(prefs.getInt(_dismissedKey), widget.now())) return;
      final email = await widget.load();
      if (mounted && email.needsAttention) setState(() => _email = email);
    } catch (e) {
      if (kDebugMode) debugPrint('e-mail notice: $e');
    }
  }

  Future<void> _dismiss() async {
    setState(() => _email = null);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_dismissedKey, widget.now().millisecondsSinceEpoch);
  }

  @override
  Widget build(BuildContext context) {
    final email = _email;
    if (email == null) return const SizedBox.shrink();
    final hasEmail = email.email != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                leading: const Icon(Icons.mail_outline),
                title: Text(
                  hasEmail ? 'Falta confirmar o seu e-mail' : 'Cadastre um e-mail para poder recuperar a sua senha',
                ),
                subtitle: Text(
                  hasEmail
                      ? 'Toque no link que enviamos para o seu e-mail. Assim você consegue criar uma nova senha se esquecer a atual.'
                      : 'Se esquecer a senha, é por ele que você cria uma nova, sem precisar pedir ao administrador.',
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: _dismiss, child: const Text('Agora não')),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: widget.onOpenProfile,
                    child: Text(hasEmail ? 'Ver meu perfil' : 'Cadastrar e-mail'),
                  ),
                  const SizedBox(width: 12),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
