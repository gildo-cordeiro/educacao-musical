import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../api/lessons_api.dart';
import '../domain/access.dart';
import '../domain/accent.dart';
import '../domain/home.dart';
import '../domain/profile_name.dart';
import '../domain/roles.dart';
import '../formatters.dart';
import '../main.dart';
import '../push/web_push.dart';
import '../utils.dart';
import 'calendar_screen.dart';
import 'catalog_screen.dart';
import 'create_school_screen.dart';
import 'edit_name_dialog.dart';
import 'email_notice_card.dart';
import 'enrollments_screen.dart';
import 'home_summary.dart';
import 'invoices_screen.dart';
import 'leads_screen.dart';
import 'lessons_screen.dart';
import 'notifications_card.dart';
import 'payouts_screen.dart';
import 'profile_screen.dart';
import 'role_picker_screen.dart';
import 'school_logo.dart';
import 'school_settings_screen.dart';
import 'students_screen.dart';
import 'teachers_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<_Session> _session = _load();
  String? _savedName;
  int _refresh = 0;
  final _push = WebPush(api);

  Future<_Session> _load() async {
    final userId = supabase.auth.currentUser?.id;
    final saved = userId == null ? null : await activeRole.saved(userId);
    activeRole.use(saved);
    final profile = await api.getJson('/profile');
    schoolAccent.value = parseAccent(profile['accentColor'] as String?);
    final roles = rolesOf(profile);
    final role = chooseRole(roles, saved);
    activeRole.use(role);
    final logo = roles.isEmpty ? null : await _loadLogo();
    return _Session(profile, roles, role, logo);
  }

  Future<Uint8List?> _loadLogo() async {
    try {
      return await api.getBytes('/school/logo');
    } catch (_) {
      return null;
    }
  }

  Future<void> _pick(_Session session, String role) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId != null) await activeRole.choose(userId, role);
    if (mounted) setState(() => _session = _load());
  }

  void _switchRole(_Session session) {
    activeRole.use(null);
    setState(() => _session = Future.value(session.withRole(null)));
  }

  Future<void> _editName(String? current) async {
    final saved = await showDialog<String>(
      context: context,
      builder: (_) => EditNameDialog(initialName: current),
    );
    if (saved != null && mounted) setState(() => _savedName = saved);
  }

  Future<void> _openProfile(_Session session, String role) async {
    final schoolName = session.profile['schoolName'] as String?;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ProfileScreen(
        name: greetingName(_savedName ?? session.profile['name'], supabase.auth.currentUser?.email),
        roleLine: [roleLabel(role), schoolName].whereType<String>().join(' · '),
        login: supabase.auth.currentUser?.email ?? '',
        onNameChanged: (saved) {
          if (mounted) setState(() => _savedName = saved);
        },
      ),
    ));
    if (mounted) setState(() => _refresh++);
  }

  Future<void> _open(WidgetBuilder screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: screen));
    if (mounted) setState(() => _refresh++);
  }

  Future<void> _openLesson(Access access, int id) async {
    try {
      final day = await loadLessonDay(dateOnly(DateTime.now()));
      final lesson = day.lessons.where((l) => l['id'] == id).firstOrNull;
      if (lesson == null || !mounted) return;
      await openLessonRecord(
        context,
        lesson,
        holiday: day.holiday != null,
        showTeacher: access.isOwner || access.can('agenda_view_others'),
        canMakeup: access.can('makeup_schedule'),
      );
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _signOut() async {
    try {
      await _push.disable();
    } catch (_) {
      // Signing out must work offline too.
    }
    activeRole.use(null);
    await supabase.auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_Session>(
      future: _session,
      builder: (context, snap) {
        if (snap.hasError) {
          return _ErrorView(error: snap.error!, onRetry: () => setState(() => _session = _load()));
        }
        if (!snap.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final session = snap.data!;
        final role = session.role;
        if (session.roles.isEmpty) {
          return CreateSchoolScreen(
            onCreated: () => setState(() => _session = _load()),
            onSignOut: _signOut,
          );
        }
        if (role == null) {
          return RolePickerScreen(roles: session.roles, onPick: (r) => _pick(session, r), onSignOut: _signOut);
        }
        final isOwner = role == ownerRole;
        final access = Access.fromProfile(session.profile, role);
        final items = isOwner ? _ownerMenu(access) : _teacherMenu(access);
        return Scaffold(
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              HomeHeader(
                name: greetingName(_savedName ?? session.profile['name'], supabase.auth.currentUser?.email),
                isOwner: isOwner,
                schoolName: session.profile['schoolName'] as String?,
                logo: session.logo,
                onEditName: _editName,
                onOpenProfile: () => _openProfile(session, role),
                onSignOut: _signOut,
                onSwitchRole: session.roles.length > 1 ? () => _switchRole(session) : null,
              ),
              const SizedBox(height: 24),
              EmailNoticeCard(
                key: ValueKey(_refresh),
                onOpenProfile: () => _openProfile(session, role),
              ),
              if (isOwner) NotificationsCard(load: _push.prompt, enable: _push.enable),
              HomeSummaryView(
                key: ValueKey((role, _refresh)),
                isOwner: isOwner,
                onOpenInvoices: () => _open(_openInvoices),
                onOpenPayouts: () => _open(_openPayouts),
                onOpenTrials: () => _open(isOwner ? _openLeadsAsOwner : _openLeadsAsTeacher),
                onOpenAgenda: () => _open(_openCalendar(access)),
                onOpenLesson: (id) => _openLesson(access, id),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 24, bottom: 8),
                child: Text('Atalhos',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              ),
              MenuGrid(items: items),
            ],
          ),
        );
      },
    );
  }
}

class _Session {
  const _Session(this.profile, this.roles, this.role, this.logo);
  final Map<String, dynamic> profile;
  final List<String> roles;
  final String? role;
  final Uint8List? logo;

  _Session withRole(String? role) => _Session(profile, roles, role, logo);
}

/// [name] is null when the profile has no real name yet; the user is then asked for one
/// instead of being greeted by their login.
class HomeHeader extends StatelessWidget {
  const HomeHeader({
    super.key,
    required this.name,
    required this.isOwner,
    this.schoolName,
    this.logo,
    required this.onEditName,
    required this.onOpenProfile,
    required this.onSignOut,
    this.onSwitchRole,
    this.today,
  });
  final DateTime? today;
  final String? name;
  final bool isOwner;
  final String? schoolName;
  final Uint8List? logo;
  final void Function(String? current) onEditName;
  final VoidCallback onOpenProfile;
  final VoidCallback onSignOut;
  final VoidCallback? onSwitchRole;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(children: [
      if (logo != null) ...[
        SchoolLogo(bytes: logo),
        const SizedBox(width: 12),
      ],
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(isOwner ? (schoolName ?? 'Minha escola') : 'Área do professor',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.w600)),
          Text(name == null ? 'Olá!' : 'Olá, $name',
              style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w600)),
          Text(longDate(today ?? DateTime.now()),
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          if (name == null)
            TextButton.icon(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () => onEditName(null),
              icon: const Icon(Icons.edit, size: 18),
              label: const Text('Informe seu nome'),
            ),
        ]),
      ),
      if (name != null)
        IconButton(
          tooltip: 'Meu perfil',
          icon: const Icon(Icons.account_circle_outlined),
          onPressed: onOpenProfile,
        ),
      if (onSwitchRole != null)
        IconButton(
          tooltip: 'Trocar perfil',
          icon: const Icon(Icons.switch_account),
          onPressed: onSwitchRole,
        ),
      IconButton(
        tooltip: 'Sair',
        icon: const Icon(Icons.logout),
        onPressed: onSignOut,
      ),
    ]);
  }
}

/// Tile height fits the icon, a two-line title and "Em construção", with room for larger system fonts.
class MenuGrid extends StatelessWidget {
  const MenuGrid({super.key, required this.items});
  final List<MenuItem> items;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 220,
        mainAxisExtent: 88 + 76 * textScale,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
      ),
      itemCount: items.length,
      itemBuilder: (context, i) => _MenuTile(item: items[i]),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({required this.item});
  final MenuItem item;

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
            const SizedBox(height: 12),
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

class MenuItem {
  const MenuItem(this.icon, this.title, [this.open]);
  final IconData icon;
  final String title;
  final WidgetBuilder? open;
}

Widget _openStudentsAsOwner(BuildContext _) => const StudentsScreen(canEdit: true);
Widget _openStudentsAsTeacher(BuildContext _) => const StudentsScreen(canEdit: false);
Widget _openTeachers(BuildContext _) => const TeachersScreen();
Widget _openEnrollments(BuildContext _) => const EnrollmentsScreen();
Widget _openSchoolSettings(BuildContext _) => const SchoolSettingsScreen();
Widget _openCatalog(BuildContext _) => const CatalogScreen();
WidgetBuilder _openCalendar(Access access) => (_) => CalendarScreen(access: access);
Widget _openInvoices(BuildContext _) => const InvoicesScreen();
Widget _openPayouts(BuildContext _) => const PayoutsScreen();
Widget _openLeadsAsOwner(BuildContext _) => const LeadsScreen(canEdit: true);
Widget _openLeadsAsTeacher(BuildContext _) => const LeadsScreen(canEdit: false);

List<MenuItem> _ownerMenu(Access access) => [
  MenuItem(Icons.people, 'Alunos', _openStudentsAsOwner),
  MenuItem(Icons.person_add, 'Interessados e aulas experimentais', _openLeadsAsOwner),
  MenuItem(Icons.assignment, 'Matrículas', _openEnrollments),
  MenuItem(Icons.calendar_month, 'Aulas e agenda', _openCalendar(access)),
  MenuItem(Icons.attach_money, 'Mensalidades', _openInvoices),
  MenuItem(Icons.payments, 'Repasses aos professores', _openPayouts),
  MenuItem(Icons.school, 'Professores', _openTeachers),
  MenuItem(Icons.settings, 'Instrumentos, salas e planos', _openCatalog),
  MenuItem(Icons.business, 'Dados da escola', _openSchoolSettings),
];

List<MenuItem> _teacherMenu(Access access) => [
  MenuItem(Icons.calendar_month, 'Minha agenda', _openCalendar(access)),
  MenuItem(Icons.people, 'Meus alunos', _openStudentsAsTeacher),
  MenuItem(Icons.person_add, 'Minhas aulas experimentais', _openLeadsAsTeacher),
];

String _messageOf(Object error) {
  if (error is String) return error;
  if (isNetworkError(error) || error is ApiException) return friendlyError(error);
  return 'Não foi possível carregar seu perfil. Verifique a internet e tente de novo.';
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(
              _messageOf(error),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Tentar de novo')),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => supabase.auth.signOut(),
              child: const Text('Sair'),
            ),
          ]),
        ),
      ),
    );
  }
}
