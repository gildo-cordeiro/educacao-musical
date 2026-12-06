import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../main.dart';
import 'tela_aluno_form.dart';

/// Lista de alunos com busca. O dono pode cadastrar e editar;
/// o professor só vê os alunos dele (o banco já filtra isso).
class TelaAlunos extends StatefulWidget {
  const TelaAlunos({super.key, required this.podeEditar});
  final bool podeEditar;

  @override
  State<TelaAlunos> createState() => _TelaAlunosState();
}

class _TelaAlunosState extends State<TelaAlunos> {
  late Future<List<Map<String, dynamic>>> _alunos;
  String _busca = '';
  bool _mostrarInativos = false;

  @override
  void initState() {
    super.initState();
    _recarregar();
  }

  void _recarregar() {
    setState(() {
      _alunos = supabase
          .from('alunos')
          .select('*, responsavel:responsaveis(*)')
          .order('nome');
    });
  }

  Future<void> _abrirFormulario([Map<String, dynamic>? aluno]) async {
    final salvou = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => TelaAlunoForm(aluno: aluno)),
    );
    if (salvou == true) _recarregar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.podeEditar ? 'Alunos' : 'Meus alunos'),
        actions: [
          IconButton(
            tooltip: _mostrarInativos ? 'Esconder inativos' : 'Mostrar inativos',
            icon: Icon(_mostrarInativos ? Icons.visibility : Icons.visibility_off),
            onPressed: () => setState(() => _mostrarInativos = !_mostrarInativos),
          ),
        ],
      ),
      floatingActionButton: widget.podeEditar
          ? FloatingActionButton.extended(
              onPressed: () => _abrirFormulario(),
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
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _busca = v.toLowerCase()),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _alunos,
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(child: Text('Erro ao carregar: ${snap.error}'));
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final lista = snap.data!
                    .where((a) => _mostrarInativos || a['ativo'] == true)
                    .where((a) => (a['nome'] as String).toLowerCase().contains(_busca))
                    .toList();
                if (lista.isEmpty) {
                  return const Center(child: Text('Nenhum aluno encontrado.'));
                }
                return RefreshIndicator(
                  onRefresh: () async => _recarregar(),
                  child: ListView.separated(
                    itemCount: lista.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final a = lista[i];
                      return ListTile(
                        leading: CircleAvatar(child: Text((a['nome'] as String)[0].toUpperCase())),
                        title: Text(a['nome']),
                        subtitle: Text(_resumo(a)),
                        trailing: a['ativo'] == true
                            ? null
                            : const Chip(label: Text('Inativo')),
                        onTap: widget.podeEditar ? () => _abrirFormulario(a) : null,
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

  String _resumo(Map<String, dynamic> a) {
    final partes = <String>[];
    final nasc = a['data_nascimento'];
    if (nasc != null) {
      partes.add('${idade(DateTime.parse(nasc))} anos');
    }
    if (a['telefone'] != null) partes.add(a['telefone']);
    final resp = a['responsavel'];
    if (resp != null) partes.add('Resp.: ${resp['nome']}');
    return partes.join(' · ');
  }
}

int idade(DateTime nascimento) {
  final hoje = DateTime.now();
  var anos = hoje.year - nascimento.year;
  if (hoje.month < nascimento.month ||
      (hoje.month == nascimento.month && hoje.day < nascimento.day)) {
    anos--;
  }
  return anos;
}

final formatoData = DateFormat('dd/MM/yyyy');
