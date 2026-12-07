import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/invoices.dart';
import '../formatters.dart';
import '../main.dart';
import '../utils.dart';
import 'record_payment_dialog.dart';

const _invoiceSelect = '*, enrollment:enrollments(instrument:instruments(name), '
    'student:students(name, phone, guardian:guardians(name, phone)))';

class InvoicesScreen extends StatefulWidget {
  const InvoicesScreen({super.key});

  @override
  State<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends State<InvoicesScreen> {
  DateTime _month = monthStart(DateTime.now());
  late Future<List<Map<String, dynamic>>> _invoices;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() => _invoices = _load(_month));
  }

  // ADR 0010: opening a month is what creates its invoices.
  Future<List<Map<String, dynamic>>> _load(DateTime month) async {
    final reference = toDbDate(month);
    await supabase.rpc('generate_invoices', params: {'p_month': reference});
    return supabase.from('invoices_with_status').select(_invoiceSelect).eq('reference_month', reference);
  }

  void _changeMonth(int months) {
    _month = addMonths(_month, months);
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mensalidades')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
          child: Row(children: [
            IconButton(
              tooltip: 'Mês anterior',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => _changeMonth(-1),
            ),
            Expanded(
              child: Text(formatMonth(_month),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
            ),
            IconButton(
              tooltip: 'Próximo mês',
              icon: const Icon(Icons.chevron_right),
              onPressed: () => _changeMonth(1),
            ),
          ]),
        ),
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _invoices,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError) {
                return Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Text(loadErrorMessage, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: _reload, child: const Text('Tentar de novo')),
                  ]),
                );
              }
              return RefreshIndicator(
                onRefresh: () async => _reload(),
                child: InvoicesView(invoices: snap.data!, onChanged: _reload),
              );
            },
          ),
        ),
      ]),
    );
  }
}

/// Totals, filters and the list for one month's invoices.
class InvoicesView extends StatefulWidget {
  const InvoicesView({
    super.key,
    required this.invoices,
    required this.onChanged,
    this.savePayment,
    this.undoPayment,
  });
  final List<Map<String, dynamic>> invoices;

  /// Called after a payment is recorded or undone, so the month is loaded again.
  final VoidCallback onChanged;

  /// Passed to [RecordPaymentDialog]; replaced in tests.
  final SavePayment? savePayment;

  /// Defaults to the `undo_payment` SQL function, which answers whether the payout was kept; replaced in tests.
  final Future<bool> Function(Map<String, dynamic> invoice)? undoPayment;

  @override
  State<InvoicesView> createState() => _InvoicesViewState();
}

class _InvoicesViewState extends State<InvoicesView> {
  String? _status;
  String _search = '';

  Future<void> _remind(Map<String, dynamic> invoice) async {
    final uri = whatsAppUri(reminderContact(invoice).phone, reminderMessage(invoice));
    if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível abrir o WhatsApp. Confira o telefone do aluno.')),
        );
      }
    }
  }

  Future<void> _recordPayment(Map<String, dynamic> invoice) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => RecordPaymentDialog(invoice: invoice, save: widget.savePayment),
    );
    if (saved == true) widget.onChanged();
  }

  Future<void> _undoPayment(Map<String, dynamic> invoice) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Desfazer pagamento?'),
        content: Text('A mensalidade de ${studentName(invoice)} volta a ficar em aberto. '
            'O repasse do professor é removido se ainda não foi pago.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Desfazer')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final undo = widget.undoPayment ??
          (i) async => await supabase.rpc('undo_payment', params: {'p_invoice': i['id']}) as bool;
      final payoutKept = await undo(invoice);
      messenger.showSnackBar(SnackBar(
        content: Text(payoutKept
            ? 'Pagamento desfeito. O repasse já tinha sido pago ao professor e foi mantido.'
            : 'Pagamento desfeito.'),
      ));
      widget.onChanged();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.invoices;
    final list = filterInvoices(all, status: _status, search: _search);
    final counts = <String, int>{};
    for (final i in all) {
      counts.update(i['computed_status'], (n) => n + 1, ifAbsent: () => 1);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      children: [
        _TotalsCard(totals: monthTotals(all)),
        const SizedBox(height: 12),
        TextField(
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Buscar aluno'),
          onChanged: (v) => setState(() => _search = v),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            ChoiceChip(
              label: Text('Todas (${all.length})'),
              selected: _status == null,
              onSelected: (_) => setState(() => _status = null),
            ),
            for (final e in invoiceStatusLabels.entries) ...[
              const SizedBox(width: 8),
              ChoiceChip(
                label: Text('${e.value} (${counts[e.key] ?? 0})'),
                selected: _status == e.key,
                onSelected: (_) => setState(() => _status = _status == e.key ? null : e.key),
              ),
            ],
          ]),
        ),
        const SizedBox(height: 12),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Text(all.isEmpty ? 'Nenhuma mensalidade neste mês.' : 'Nenhuma mensalidade encontrada.',
                textAlign: TextAlign.center),
          ),
        for (final (i, invoice) in list.indexed) ...[
          if (i > 0) const SizedBox(height: 8),
          _InvoiceTile(
            invoice: invoice,
            onRemind: () => _remind(invoice),
            onRecordPayment: () => _recordPayment(invoice),
            onUndoPayment: () => _undoPayment(invoice),
          ),
        ],
      ],
    );
  }
}

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({required this.totals});
  final MonthTotals totals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget total(String label, num value, Color color) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(formatCurrency(value),
                  style: theme.textTheme.titleMedium?.copyWith(color: color, fontWeight: FontWeight.w600)),
            ),
          ]),
        );
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          total('Previsto', totals.expected, theme.colorScheme.onSurface),
          const SizedBox(width: 8),
          total('Recebido', totals.received, theme.colorScheme.primary),
          const SizedBox(width: 8),
          total('Pendente', totals.pending, theme.colorScheme.error),
        ]),
      ),
    );
  }
}

class _InvoiceTile extends StatelessWidget {
  const _InvoiceTile({
    required this.invoice,
    required this.onRemind,
    required this.onRecordPayment,
    required this.onUndoPayment,
  });
  final Map<String, dynamic> invoice;
  final VoidCallback onRemind;
  final VoidCallback onRecordPayment;
  final VoidCallback onUndoPayment;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = invoice['computed_status'] as String;
    final statusColor = switch (status) {
      'overdue' => scheme.error,
      'due_soon' => scheme.primary,
      _ => scheme.onSurfaceVariant,
    };
    final paid = status == 'paid';
    final due = shortDateFormat.format(DateTime.parse(invoice['due_date']));
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        title: Text('${studentName(invoice)} · ${instrumentName(invoice)}'),
        subtitle: Text.rich(TextSpan(children: [
          TextSpan(text: 'Vence $due · ${formatCurrency(invoice['amount'])}\n'),
          TextSpan(
            text: paid ? paymentSummary(invoice) : invoiceStatusLabels[status],
            style: TextStyle(color: statusColor, fontWeight: FontWeight.w600),
          ),
        ])),
        isThreeLine: true,
        onTap: paid ? null : onRecordPayment,
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (canRemind(invoice))
            IconButton(
              tooltip: 'Lembrar pelo WhatsApp',
              icon: const Icon(Icons.chat),
              onPressed: onRemind,
            ),
          if (paid)
            IconButton(
              tooltip: 'Desfazer pagamento',
              icon: const Icon(Icons.undo),
              onPressed: onUndoPayment,
            )
          else
            IconButton(
              tooltip: 'Dar baixa',
              icon: const Icon(Icons.check_circle_outline),
              onPressed: onRecordPayment,
            ),
        ]),
      ),
    );
  }
}
