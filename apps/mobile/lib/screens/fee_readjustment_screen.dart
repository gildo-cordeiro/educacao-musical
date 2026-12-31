import 'package:material_ui/material_ui.dart';

import '../api/fee_readjustment_api.dart';
import '../domain/fee_readjustment.dart';
import '../formatters.dart';
import '../utils.dart';

typedef FeePreview = Future<FeeReadjustmentSummary> Function(String month, List<int> enrollmentIds);

class FeeReadjustmentScreen extends StatefulWidget {
  const FeeReadjustmentScreen({super.key, required this.differences, this.now, this.preview, this.apply});

  final List<FeeDifference> differences;
  final DateTime? now;
  final FeePreview? preview;
  final FeePreview? apply;

  @override
  State<FeeReadjustmentScreen> createState() => _FeeReadjustmentScreenState();
}

class _FeeReadjustmentScreenState extends State<FeeReadjustmentScreen> {
  late final List<FeeGroup> _groups = groupFeeDifferences(widget.differences);
  late final List<DateTime> _months = readjustmentMonths(widget.now ?? DateTime.now());
  late DateTime _month = _months[1];
  late final Set<FeeGroup> _chosen = {for (final g in _groups) if (g.preselected) g};
  FeeReadjustmentSummary? _summary;
  bool _saving = false;
  int _request = 0;

  List<int> get _ids => [
        for (final g in _groups)
          if (_chosen.contains(g)) ...[for (final m in g.members) m.enrollmentId],
      ];

  FeePreview get _previewCall => widget.preview ?? previewFeeReadjustment;
  FeePreview get _applyCall => widget.apply ?? applyFeeReadjustment;

  @override
  void initState() {
    super.initState();
    _refreshSummary();
  }

  Future<void> _refreshSummary() async {
    final request = ++_request;
    setState(() => _summary = null);
    final ids = _ids;
    if (ids.isEmpty) return;
    try {
      final summary = await _previewCall(readjustmentMonthValue(_month), ids);
      if (mounted && request == _request) setState(() => _summary = summary);
    } catch (e) {
      if (mounted && request == _request) showError(context, e, onRetry: _refreshSummary);
    }
  }

  Future<void> _confirm() async {
    setState(() => _saving = true);
    try {
      await _applyCall(readjustmentMonthValue(_month), _ids);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showError(context, e, onRetry: _confirm);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _plural(int count, String one, String many) => '$count ${count == 1 ? one : many}';

  Widget _group(FeeGroup group) {
    final increase = group.monthlyIncrease;
    return Card(
      margin: EdgeInsets.zero,
      child: CheckboxListTile(
        value: _chosen.contains(group),
        onChanged: (value) {
          setState(() => value == true ? _chosen.add(group) : _chosen.remove(group));
          _refreshSummary();
        },
        controlAffinity: ListTileControlAffinity.leading,
        title: Text('${group.planName} · ${group.instrumentNames.join(', ')}'),
        subtitle: Text(
          '${_plural(group.members.length, 'matrícula', 'matrículas')}'
          '${group.members.length == 1 ? ' · ${group.members.first.studentName}' : ''}\n'
          '${formatCurrency(group.currentFee)} → ${formatCurrency(group.planFee)} '
          '${increase >= 0 ? '+' : '-'} ${formatCurrency(increase.abs())} por mês'
          '${group.preselected ? '' : '\nParece um valor combinado à parte; vem desmarcado.'}',
        ),
        isThreeLine: true,
      ),
    );
  }

  Widget _summaryCard(BuildContext context) {
    final summary = _summary;
    final lines = <Widget>[const Text('Resumo', style: TextStyle(fontWeight: FontWeight.bold))];
    if (_ids.isEmpty) {
      lines.add(const Text('Escolha ao menos um grupo de matrículas.'));
    } else if (summary == null) {
      lines.add(const Text('Calculando...'));
    } else {
      final monthLabel = readjustmentMonthLabel(_month).toLowerCase();
      lines
        ..add(Text(
          '${_plural(summary.enrollments, 'matrícula', 'matrículas')} · '
          '${_plural(summary.openInvoices, 'cobrança em aberto', 'cobranças em aberto')} de $monthLabel em diante '
          '${summary.openInvoices == 1 ? 'será atualizada' : 'serão atualizadas'}',
        ))
        ..add(Text(
          'Mensalidades por mês: ${formatCurrency(summary.monthlyBefore)} → ${formatCurrency(summary.monthlyAfter)}',
        ))
        ..add(Text(
          summary.paidInvoicesKept > 0
              ? '${_plural(summary.paidInvoicesKept, 'cobrança já paga fica', 'cobranças já pagas ficam')} '
                  'como ${summary.paidInvoicesKept == 1 ? 'está' : 'estão'}.'
              : 'Cobranças pagas e de meses anteriores ficam como estão.',
        ));
    }
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: lines),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ids = _ids;
    return Scaffold(
      appBar: AppBar(title: const Text('Reajustar mensalidades')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Aplica o preço atual do plano às matrículas ativas.'),
          const SizedBox(height: 12),
          DropdownButtonFormField<DateTime>(
            initialValue: _month,
            decoration: const InputDecoration(
              labelText: 'Valer a partir de',
              helperText: 'Cobranças pagas e de meses anteriores não mudam.',
            ),
            items: [for (final m in _months) DropdownMenuItem(value: m, child: Text(readjustmentMonthLabel(m)))],
            onChanged: (value) {
              if (value == null) return;
              setState(() => _month = value);
              _refreshSummary();
            },
          ),
          const SizedBox(height: 12),
          for (final group in _groups) ...[_group(group), const SizedBox(height: 8)],
          const SizedBox(height: 4),
          _summaryCard(context),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving || ids.isEmpty || _summary == null ? null : _confirm,
            child: Text('Reajustar ${_plural(ids.length, 'matrícula', 'matrículas')}'),
          ),
        ],
      ),
    );
  }
}
