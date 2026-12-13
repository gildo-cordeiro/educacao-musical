import 'package:material_ui/material_ui.dart';

import '../domain/roles.dart';

class RolePickerScreen extends StatelessWidget {
  const RolePickerScreen({super.key, required this.roles, required this.onPick, required this.onSignOut});

  final List<String> roles;
  final ValueChanged<String> onPick;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
        children: [
          Text('Com qual perfil você quer entrar?',
              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text('Você pode trocar depois, pelo botão de perfil na tela inicial.',
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 24),
          for (final role in roles) ...[
            Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: Icon(role == ownerRole ? Icons.admin_panel_settings : Icons.school,
                    color: theme.colorScheme.primary),
                title: Text(roleLabel(role)),
                subtitle: Text(role == ownerRole ? 'Toda a escola' : 'Suas aulas e seus alunos'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => onPick(role),
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 16),
          TextButton(onPressed: onSignOut, child: const Text('Sair')),
        ],
      ),
    );
  }
}
