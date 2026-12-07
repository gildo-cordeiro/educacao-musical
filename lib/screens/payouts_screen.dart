import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/payouts.dart';
import '../formatters.dart';
import '../main.dart';
import '../utils.dart';
import 'mark_payouts_paid_dialog.dart';

const _payoutSelect = 'id, amount, status, paid_on, teacher:teachers(id, name, pix_key), '
    'invoice:invoices!inner(reference_month, enrollment:enrollments(student:students(name), '
    'instrument:instruments(name)))';

class PayoutsScreen extends StatefulWidget {
  const PayoutsScreen({super.key});

  @override
  State<PayoutsScreen> createState() => _PayoutsScreenState();
}

class _PayoutsScreenState extends State<PayoutsScreen> {
  DateTime _month = monthStart(DateTime.now());
  late Future<List<Map<String, dynamic>>> _payouts;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() => _payouts = _load(_month));
  }

  // Errors already show in place of the list.
  Future<void> _refresh() {
    _reload();
    return _payouts.then((_) {}, onError: (_) {});
  }

  // A payout belongs to the month of the fee it comes from, as on the monthly fees screen.
  Future<List<Map<String, dynamic>>> _load(DateTime month) =>
      supabase.from('payouts').select(_payoutSelect).eq('invoice.reference_month', toDbDate(month));

  Future<void> _markPaid(List<int> ids, DateTime paidOn) async {
    await supabase.rpc('mark_payouts_paid', params: {'p_ids': ids, 'p_paid_on': toDbDate(paidOn)});
    if (mounted) _reload();
  }

  Future<void> _undo(int id) async {
    await supabase.rpc('undo_payout_payment', params: {'p_id': id});
    if (mounted) _reload();
  }

  void _changeMonth(int months) {
    _month = addMonths(_month, months);
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Repasses aos professores')),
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
            future: _payouts,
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
                onRefresh: _refresh,
                child: PayoutsView(payouts: snap.data!, markPaid: _markPaid, undo: _undo),
              );
            },
          ),
        ),
      ]),
    );
  }
}

/// Month totals and one card per teacher.
class PayoutsView extends StatelessWidget {
  const PayoutsView({super.key, required this.payouts, required this.markPaid, required this.undo});
  final List<Map<String, dynamic>> payouts;
  final Future<void> Function(List<int> ids, DateTime paidOn) markPaid;
  final Future<void> Function(int id) undo;

  Future<void> _confirmPaid(BuildContext context, TeacherPayouts teacher, List<Map<String, dynamic>> items) {
    return showDialog<bool>(
      context: context,
      builder: (_) => MarkPayoutsPaidDialog(
        teacherName: teacher.name,
        amount: payoutTotals(items).pending,
        count: items.length,
        save: (paidOn) => markPaid([for (final p in items) p['id'] as int], paidOn),
      ),
    );
  }

  Future<void> _confirmUndo(BuildContext context, Map<String, dynamic> payout) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Desfazer pagamento?'),
        content: Text('O repasse de ${payoutStudentName(payout)} volta para "a pagar".'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Desfazer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await undo(payout['id'] as int);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final groups = groupPayoutsByTeacher(payouts);
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      children: [
        _TotalsCard(totals: payoutTotals(payouts)),
        if (groups.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Text('Nenhum repasse neste mês. Eles aparecem quando uma mensalidade é paga.',
                textAlign: TextAlign.center),
          ),
        for (final teacher in groups) ...[
          const SizedBox(height: 12),
          _TeacherCard(
            teacher: teacher,
            onPayAll: () => _confirmPaid(
                context, teacher, [for (final p in teacher.payouts) if (!isPaid(p)) p]),
          ),
          for (final payout in teacher.payouts) ...[
            const SizedBox(height: 8),
            _PayoutTile(
              payout: payout,
              onMarkPaid: () => _confirmPaid(context, teacher, [payout]),
              onUndo: () => _confirmUndo(context, payout),
            ),
          ],
        ],
      ],
    );
  }
}

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({required this.totals});
  final PayoutTotals totals;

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
          total('Total', totals.total, theme.colorScheme.onSurface),
          const SizedBox(width: 8),
          total('Pago', totals.paid, theme.colorScheme.primary),
          const SizedBox(width: 8),
          total('A pagar', totals.pending, theme.colorScheme.error),
        ]),
      ),
    );
  }
}

class _TeacherCard extends StatelessWidget {
  const _TeacherCard({required this.teacher, required this.onPayAll});
  final TeacherPayouts teacher;
  final VoidCallback onPayAll;

  Future<void> _copyPix(BuildContext context, String pixKey) async {
    await Clipboard.setData(ClipboardData(text: pixKey));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Chave Pix copiada.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final totals = teacher.totals;
    final pixKey = teacher.pixKey;
    final muted = theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(teacher.name, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
          Row(children: [
            Expanded(
              child: Text(pixKey == null ? 'Sem chave Pix cadastrada' : 'Pix: $pixKey',
                  style: muted),
            ),
            if (pixKey != null)
              IconButton(
                tooltip: 'Copiar chave Pix',
                icon: const Icon(Icons.copy),
                onPressed: () => _copyPix(context, pixKey),
              ),
          ]),
          Text('A pagar ${formatCurrency(totals.pending)} · Pago ${formatCurrency(totals.paid)}', style: muted),
          if (totals.pending > 0) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: onPayAll,
              icon: const Icon(Icons.done_all),
              label: Text('Pagar tudo · ${formatCurrency(totals.pending)}'),
            ),
          ],
        ]),
      ),
    );
  }
}

class _PayoutTile extends StatelessWidget {
  const _PayoutTile({required this.payout, required this.onMarkPaid, required this.onUndo});
  final Map<String, dynamic> payout;
  final VoidCallback onMarkPaid;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final paid = isPaid(payout);
    final status = paid ? 'Pago em ${shortDateFormat.format(DateTime.parse(payout['paid_on']))}' : 'A pagar';
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        title: Text('${payoutStudentName(payout)} · ${payoutInstrumentName(payout)}'),
        subtitle: Text.rich(TextSpan(children: [
          TextSpan(text: '${formatCurrency(payout['amount'])} · '),
          TextSpan(
            text: status,
            style: TextStyle(color: paid ? scheme.primary : scheme.error, fontWeight: FontWeight.w600),
          ),
        ])),
        trailing: paid
            ? IconButton(tooltip: 'Desfazer pagamento', icon: const Icon(Icons.undo), onPressed: onUndo)
            : IconButton(
                tooltip: 'Marcar como pago',
                icon: const Icon(Icons.check_circle_outline),
                onPressed: onMarkPaid,
              ),
      ),
    );
  }
}
