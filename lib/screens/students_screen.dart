import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../utils.dart';
import 'student_form_screen.dart';
import 'student_profile_screen.dart';

class StudentsScreen extends StatefulWidget {
  const StudentsScreen({super.key, required this.canEdit});
  final bool canEdit;

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  late Future<List<Map<String, dynamic>>> _students;
  String _search = '';
  bool _showInactive = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _students = supabase
          .from('students')
          .select('*, guardian:guardians(*)')
          .order('name');
    });
  }

  Future<void> _openForm() async {
    final saved = await Navigator.of(context).push<int>(
      MaterialPageRoute(builder: (_) => const StudentFormScreen()),
    );
    if (saved != null) _reload();
  }

  // Reloads on return because the profile may have edited the student.
  Future<void> _openProfile(Map<String, dynamic> student) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => StudentProfileScreen(studentId: student['id'], isOwner: widget.canEdit)),
    );
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.canEdit ? 'Alunos' : 'Meus alunos'),
        actions: [
          IconButton(
            tooltip: _showInactive ? 'Esconder inativos' : 'Mostrar inativos',
            icon: Icon(_showInactive ? Icons.visibility : Icons.visibility_off),
            onPressed: () => setState(() => _showInactive = !_showInactive),
          ),
        ],
      ),
      floatingActionButton: widget.canEdit
          ? FloatingActionButton.extended(
              onPressed: () => _openForm(),
              icon: const Icon(Icons.person_add),
              label: const Text('Novo aluno'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Buscar pelo nome',
              ),
              onChanged: (v) => setState(() => _search = v.toLowerCase()),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _students,
              builder: (context, snap) {
                if (snap.hasError) {
                  return const Center(child: Text(loadErrorMessage));
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final list = snap.data!
                    .where((a) => _showInactive || a['active'] == true)
                    .where((a) => (a['name'] as String).toLowerCase().contains(_search))
                    .toList();
                if (list.isEmpty) {
                  return const Center(child: Text('Nenhum aluno encontrado.'));
                }
                return RefreshIndicator(
                  onRefresh: () async => _reload(),
                  child: ListView.separated(
                    itemCount: list.length,
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final a = list[i];
                      return Card(
                        margin: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          leading: CircleAvatar(child: Text((a['name'] as String)[0].toUpperCase())),
                          title: Text(a['name']),
                          subtitle: Text(_summary(a)),
                          trailing: a['active'] == true
                              ? null
                              : const Chip(label: Text('Inativo')),
                          onTap: () => _openProfile(a),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _summary(Map<String, dynamic> a) {
    final parts = <String>[];
    final birth = a['birth_date'];
    if (birth != null) {
      parts.add('${ageFrom(DateTime.parse(birth))} anos');
    }
    if (a['phone'] != null) parts.add(a['phone']);
    final guardian = a['guardian'];
    if (guardian != null) parts.add('Resp.: ${guardian['name']}');
    return parts.join(' · ');
  }
}

int ageFrom(DateTime birthDate) {
  final today = DateTime.now();
  var years = today.year - birthDate.year;
  if (today.month < birthDate.month ||
      (today.month == birthDate.month && today.day < birthDate.day)) {
    years--;
  }
  return years;
}

final dateFormat = DateFormat('dd/MM/yyyy');
