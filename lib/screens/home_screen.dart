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
          appBar: AppBar(
            title: Text('Olá, ${profile['name']}'),
            actions: [
              IconButton(
                tooltip: 'Sair',
                icon: const Icon(Icons.logout),
                onPressed: () => supabase.auth.signOut(),
              ),
            ],
          ),
          body: ListView(
            children: [
              for (final item in items)
                ListTile(
                  leading: Icon(item.icon),
                  title: Text(item.title),
                  subtitle: item.open == null ? const Text('Em construção') : null,
                  onTap: item.open == null
                      ? null
                      : () => Navigator.of(context)
                          .push(MaterialPageRoute(builder: item.open!)),
                ),
            ],
          ),
        );
      },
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
