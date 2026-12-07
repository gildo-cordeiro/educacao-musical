import 'package:material_ui/material_ui.dart';

import '../main.dart';
import 'catalog_screen.dart';
import 'enrollments_screen.dart';
import 'leads_screen.dart';
import 'students_screen.dart';
import 'teachers_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<Map<String, dynamic>> _loadProfile() {
    return supabase
        .from('profiles')
        .select('name, role')
        .eq('id', supabase.auth.currentUser!.id)
        .single();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _loadProfile(),
      builder: (context, snap) {
        if (snap.hasError) {
          return const _ErrorView(message: 'Não foi possível carregar seu perfil. Verifique a internet e tente de novo.');
        }
        if (!snap.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final profile = snap.data!;
        final isOwner = profile['role'] == 'owner';
        final items = isOwner ? _ownerMenu : _teacherMenu;
        return Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: [
                _Header(name: profile['name'], isOwner: isOwner),
                const SizedBox(height: 24),
                GridView.extent(
                  maxCrossAxisExtent: 220,
                  childAspectRatio: 1.2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [for (final item in items) _MenuTile(item: item)],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.name, required this.isOwner});
  final String name;
  final bool isOwner;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(isOwner ? 'Educação Musical' : 'Área do professor',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.w600)),
          Text('Olá, $name',
              style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w600)),
        ]),
      ),
      IconButton(
        tooltip: 'Sair',
        icon: const Icon(Icons.logout),
        onPressed: () => supabase.auth.signOut(),
      ),
    ]);
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({required this.item});
  final _MenuItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ready = item.open != null;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: ready
            ? () => Navigator.of(context).push(MaterialPageRoute(builder: item.open!))
            : null,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: ready ? 0.16 : 0.06),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(item.icon,
                  color: ready ? scheme.primary : scheme.onSurfaceVariant, size: 22),
            ),
            const Spacer(),
            Text(item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: ready ? scheme.onSurface : scheme.onSurfaceVariant)),
            if (!ready)
              Text('Em construção',
                  style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
          ]),
        ),
      ),
    );
  }
}

class _MenuItem {
  const _MenuItem(this.icon, this.title, [this.open]);
  final IconData icon;
  final String title;
  final WidgetBuilder? open;
}

Widget _openStudentsAsOwner(BuildContext _) => const StudentsScreen(canEdit: true);
Widget _openStudentsAsTeacher(BuildContext _) => const StudentsScreen(canEdit: false);
Widget _openTeachers(BuildContext _) => const TeachersScreen();
Widget _openEnrollments(BuildContext _) => const EnrollmentsScreen();
Widget _openCatalog(BuildContext _) => const CatalogScreen();
Widget _openLeadsAsOwner(BuildContext _) => const LeadsScreen(canEdit: true);
Widget _openLeadsAsTeacher(BuildContext _) => const LeadsScreen(canEdit: false);

const _ownerMenu = [
  _MenuItem(Icons.people, 'Alunos', _openStudentsAsOwner),
  _MenuItem(Icons.person_add, 'Interessados e aulas experimentais', _openLeadsAsOwner),
  _MenuItem(Icons.assignment, 'Matrículas', _openEnrollments),
  _MenuItem(Icons.calendar_month, 'Agenda'),
  _MenuItem(Icons.attach_money, 'Mensalidades'),
  _MenuItem(Icons.payments, 'Repasses aos professores'),
  _MenuItem(Icons.school, 'Professores', _openTeachers),
  _MenuItem(Icons.settings, 'Instrumentos, salas e planos', _openCatalog),
];

const _teacherMenu = [
  _MenuItem(Icons.today, 'Minhas aulas de hoje'),
  _MenuItem(Icons.calendar_month, 'Minha agenda'),
  _MenuItem(Icons.people, 'Meus alunos', _openStudentsAsTeacher),
  _MenuItem(Icons.person_add, 'Minhas aulas experimentais', _openLeadsAsTeacher),
];

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => supabase.auth.signOut(),
              child: const Text('Sair'),
            ),
          ]),
        ),
      ),
    );
  }
}
