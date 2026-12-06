import 'package:material_ui/material_ui.dart';

import '../main.dart';
import 'tela_alunos.dart';

/// Formulário para cadastrar ou editar um aluno (e o responsável, se for menor).
class TelaAlunoForm extends StatefulWidget {
  const TelaAlunoForm({super.key, this.aluno});
  final Map<String, dynamic>? aluno;

  @override
  State<TelaAlunoForm> createState() => _TelaAlunoFormState();
}

class _TelaAlunoFormState extends State<TelaAlunoForm> {
  final _form = GlobalKey<FormState>();
  final _nome = TextEditingController();
  final _telefone = TextEditingController();
  final _instagram = TextEditingController();
  final _necessidades = TextEditingController();
  final _respNome = TextEditingController();
  final _respTelefone = TextEditingController();
  final _respCpf = TextEditingController();
  DateTime? _nascimento;
  bool _ativo = true;
  bool _salvando = false;

  bool get _editando => widget.aluno != null;
  bool get _menor => _nascimento != null && idade(_nascimento!) < 18;

  @override
  void initState() {
    super.initState();
    final a = widget.aluno;
    if (a != null) {
      _nome.text = a['nome'] ?? '';
      _telefone.text = a['telefone'] ?? '';
      _instagram.text = a['instagram'] ?? '';
      _necessidades.text = a['necessidades_especificas'] ?? '';
      _ativo = a['ativo'] ?? true;
      if (a['data_nascimento'] != null) _nascimento = DateTime.parse(a['data_nascimento']);
      final r = a['responsavel'];
      if (r != null) {
        _respNome.text = r['nome'] ?? '';
        _respTelefone.text = r['telefone'] ?? '';
        _respCpf.text = r['cpf'] ?? '';
      }
    }
  }

  String? _vazioParaNull(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _escolherNascimento() async {
    final data = await showDatePicker(
      context: context,
      initialDate: _nascimento ?? DateTime(DateTime.now().year - 12),
      firstDate: DateTime(1920),
      lastDate: DateTime.now(),
    );
    if (data != null) setState(() => _nascimento = data);
  }

  Future<void> _salvar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _salvando = true);
    try {
      // 1) Responsável: só guarda se tiver nome preenchido
      int? responsavelId = widget.aluno?['responsavel_id'];
      final resp = {
        'nome': _respNome.text.trim(),
        'telefone': _vazioParaNull(_respTelefone),
        'cpf': _vazioParaNull(_respCpf),
      };
      if (_respNome.text.trim().isNotEmpty) {
        if (responsavelId == null) {
          final novo = await supabase.from('responsaveis').insert(resp).select('id').single();
          responsavelId = novo['id'];
        } else {
          await supabase.from('responsaveis').update(resp).eq('id', responsavelId);
        }
      }

      // 2) Aluno
      final dados = {
        'nome': _nome.text.trim(),
        'data_nascimento': _nascimento?.toIso8601String().substring(0, 10),
        'telefone': _vazioParaNull(_telefone),
        'instagram': _vazioParaNull(_instagram),
        'necessidades_especificas': _vazioParaNull(_necessidades),
        'responsavel_id': responsavelId,
        'ativo': _ativo,
      };
      if (_editando) {
        await supabase.from('alunos').update(dados).eq('id', widget.aluno!['id']);
      } else {
        await supabase.from('alunos').insert(dados);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro ao salvar: $e')));
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_editando ? 'Editar aluno' : 'Novo aluno')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _nome,
              decoration: const InputDecoration(labelText: 'Nome completo *'),
              textCapitalization: TextCapitalization.words,
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o nome' : null,
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.cake),
              title: Text(_nascimento == null
                  ? 'Data de nascimento'
                  : '${formatoData.format(_nascimento!)} (${idade(_nascimento!)} anos)'),
              trailing: const Icon(Icons.edit_calendar),
              onTap: _escolherNascimento,
            ),
            TextFormField(
              controller: _telefone,
              decoration: const InputDecoration(labelText: 'Telefone / WhatsApp'),
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _instagram,
              decoration: const InputDecoration(labelText: 'Instagram', prefixText: '@'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _necessidades,
              decoration: const InputDecoration(
                labelText: 'Necessidades específicas',
                helperText: 'Visível só para o dono e o professor do aluno',
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 24),
            Text(_menor ? 'Responsável (obrigatório para menor de idade)' : 'Responsável (opcional)',
                style: Theme.of(context).textTheme.titleMedium),
            TextFormField(
              controller: _respNome,
              decoration: const InputDecoration(labelText: 'Nome do responsável'),
              textCapitalization: TextCapitalization.words,
              validator: (v) => _menor && (v == null || v.trim().isEmpty)
                  ? 'Aluno menor de idade precisa de responsável'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _respTelefone,
              decoration: const InputDecoration(labelText: 'Telefone do responsável'),
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _respCpf,
              decoration: const InputDecoration(labelText: 'CPF do responsável'),
              keyboardType: TextInputType.number,
            ),
            if (_editando) ...[
              const SizedBox(height: 16),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Aluno ativo'),
                subtitle: const Text('Desative quando o aluno sair da escola'),
                value: _ativo,
                onChanged: (v) => setState(() => _ativo = v),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _salvando ? null : _salvar,
              icon: const Icon(Icons.save),
              label: Text(_salvando ? 'Salvando…' : 'Salvar'),
            ),
          ],
        ),
      ),
    );
  }
}
