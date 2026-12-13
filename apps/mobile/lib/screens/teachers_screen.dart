import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../utils.dart';
import 'teacher_form_screen.dart';

class TeachersScreen extends StatefulWidget {
  const TeachersScreen({super.key});

  @override
  State<TeachersScreen> createState() => _TeachersScreenState();
}

class _TeachersScreenState extends State<TeachersScreen> {
  late Future<List<dynamic>> _data;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _data = Future.wait([
        supabase.from('teachers').select('*, teacher_instruments(instrument_id)').order('name'),
        supabase.from('instruments').select().order('name'),
        supabase.rpc('teacher_emails'),
      ]);
    });
  }

  // Reloads even when the form was left with the back button: a save can succeed before its invite fails.
  Future<void> _openForm(List instruments, Map<String, dynamic>? teacher, Map? login) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => TeacherFormScreen(
        teacher: teacher,
        instruments: instruments,
        loginEmail: login?['email'],
        invitePending: login?['invite_pending'] ?? false,
      ),
    ));
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<dynamic>>(
      future: _data,
      builder: (context, snap) {
        final loaded = snap.hasData;
        final teachers = loaded ? snap.data![0] as List : const [];
        final instruments = loaded ? snap.data![1] as List : const [];
        final logins = <int, Map>{
          if (loaded)
            for (final e in snap.data![2] as List) e['teacher_id'] as int: e as Map,
        };
        final instrumentName = {for (final i in instruments) i['id']: i['name']};

        Widget body;
        if (snap.hasError) {
          body = LoadError(error: snap.error, onRetry: _reload);
        } else if (!loaded) {
          body = const Center(child: CircularProgressIndicator());
        } else if (teachers.isEmpty) {
          body = const Center(child: Text('Nenhum professor cadastrado.'));
        } else {
          body = ListView.separated(
            itemCount: teachers.length,
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final t = teachers[i];
              final taught = (t['teacher_instruments'] as List)
                  .map((ti) => instrumentName[ti['instrument_id']])
                  .join(', ');
              final login = logins[t['id']];
              return Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: Icon(t['active'] ? Icons.person : Icons.person_off),
                  title: Text(t['name']),
                  subtitle: Text([
                    if (taught.isNotEmpty) taught,
                    if (login == null)
                      'Sem login no app'
                    else if (login['invite_pending'] == true)
                      'Convite pendente'
                    else
                      'Com login no app',
                  ].join(' · ')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openForm(instruments, t, login),
                ),
              );
            },
          );
        }

        return Scaffold(
          appBar: AppBar(title: const Text('Professores')),
          floatingActionButton: loaded
              ? FloatingActionButton.extended(
                  onPressed: () => _openForm(instruments, null, null),
                  icon: const Icon(Icons.person_add),
                  label: const Text('Novo professor'),
                )
              : null,
          body: body,
        );
      },
    );
  }
}
