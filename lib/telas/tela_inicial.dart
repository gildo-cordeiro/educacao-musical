import 'package:material_ui/material_ui.dart';

import '../main.dart';
import 'tela_alunos.dart';

/// Tela depois do login. Busca o perfil (dono ou professor) e mostra o menu certo.
class TelaInicial extends StatelessWidget {
  const TelaInicial({super.key});

  Future<Map<String, dynamic>> _carregarUsuario() {
    return supabase
        .from('usuarios')
        .select('nome, perfil')
        .eq('id', supabase.auth.currentUser!.id)
        .single();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _carregarUsuario(),
      builder: (context, snap) {
        if (snap.hasError) {
          return _Erro(mensagem: 'Não foi possível carregar seu perfil.\n${snap.error}');
        }
        if (!snap.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final usuario = snap.data!;
        final ehDono = usuario['perfil'] == 'dono';
        final itens = ehDono ? _menuDono : _menuProfessor;
        return Scaffold(
          appBar: AppBar(
            title: Text('Olá, ${usuario['nome']}'),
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
              for (final item in itens)
                ListTile(
                  leading: Icon(item.icone),
                  title: Text(item.titulo),
                  subtitle: item.abrir == null ? const Text('Em construção') : null,
                  onTap: item.abrir == null
                      ? null
                      : () => Navigator.of(context)
                          .push(MaterialPageRoute(builder: item.abrir!)),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ItemMenu {
  const _ItemMenu(this.icone, this.titulo, [this.abrir]);
  final IconData icone;
  final String titulo;
  final WidgetBuilder? abrir;
}

Widget _abrirAlunosDono(BuildContext _) => const TelaAlunos(podeEditar: true);
Widget _abrirAlunosProfessor(BuildContext _) => const TelaAlunos(podeEditar: false);

const _menuDono = [
  _ItemMenu(Icons.people, 'Alunos', _abrirAlunosDono),
  _ItemMenu(Icons.person_add, 'Interessados e aulas experimentais'),
  _ItemMenu(Icons.assignment, 'Matrículas'),
  _ItemMenu(Icons.calendar_month, 'Agenda'),
  _ItemMenu(Icons.attach_money, 'Mensalidades'),
  _ItemMenu(Icons.payments, 'Repasses aos professores'),
  _ItemMenu(Icons.settings, 'Cadastros (professores, salas, planos)'),
];

const _menuProfessor = [
  _ItemMenu(Icons.today, 'Minhas aulas de hoje'),
  _ItemMenu(Icons.calendar_month, 'Minha agenda'),
  _ItemMenu(Icons.people, 'Meus alunos', _abrirAlunosProfessor),
];

class _Erro extends StatelessWidget {
  const _Erro({required this.mensagem});
  final String mensagem;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(mensagem, textAlign: TextAlign.center),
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
