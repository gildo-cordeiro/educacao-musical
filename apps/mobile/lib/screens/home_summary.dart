import 'package:material_ui/material_ui.dart';

import '../api/home_api.dart';
import '../domain/home.dart';
import '../formatters.dart';
import '../utils.dart';

class HomeSummaryView extends StatefulWidget {
  const HomeSummaryView({
    super.key,
    this.load = loadHomeSummary,
    required this.isOwner,
    required this.onOpenInvoices,
    required this.onOpenPayouts,
    required this.onOpenTrials,
    required this.onOpenAgenda,
    required this.onOpenLesson,
  });

  final Future<HomeSummary> Function() load;
  final bool isOwner;
  final VoidCallback onOpenInvoices;
  final VoidCallback onOpenPayouts;
  final VoidCallback onOpenTrials;
  final VoidCallback onOpenAgenda;
  final Future<void> Function(int lessonId) onOpenLesson;

  @override
  State<HomeSummaryView> createState() => _HomeSummaryViewState();
}

class _HomeSummaryViewState extends State<HomeSummaryView> {
  late Future<HomeSummary> _summary = widget.load();

  void _reload() {
    setState(() {
      _summary = widget.load();
    });
  }

  Future<void> _openLesson(int id) async {
    await widget.onOpenLesson(id);
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<HomeSummary>(
      future: _summary,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snap.hasError) {
          return Column(
            children: [
              Text(friendlyError(snap.error!), textAlign: TextAlign.center),
              TextButton(onPressed: _reload, child: const Text('Tentar de novo')),
            ],
          );
        }
        return _Content(summary: snap.data!, isOwner: widget.isOwner, view: widget, openLesson: _openLesson);
      },
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.summary, required this.isOwner, required this.view, required this.openLesson});
  final HomeSummary summary;
  final bool isOwner;
  final HomeSummaryView view;
  final Future<void> Function(int lessonId) openLesson;

  @override
  Widget build(BuildContext context) {
    final money = summary.money;
    final banner = money == null ? null : alertText(money.overdue.count, money.dueToday.count);
    final trials = summary.trials.length;
    final trialsHint = trials == 0 ? null : plural(trials, 'aula experimental', 'aulas experimentais');
    final agenda = summary.agenda;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (banner != null) ...[_AlertBanner(text: banner, onTap: view.onOpenInvoices), const SizedBox(height: 16)],
        if (money != null) ...[
          _StatRow(
            left: _Stat(
              label: 'Atrasadas',
              value: money.overdue.count,
              hint: formatCurrency(money.overdue.total),
              alert: money.overdue.count > 0,
            ),
            right: _Stat(label: 'Vencem hoje', value: money.dueToday.count, hint: formatCurrency(money.dueToday.total)),
          ),
          const SizedBox(height: 12),
          _StatRow(
            left: _Stat(
              label: 'Repasses a pagar',
              value: money.payoutsToPay.count,
              hint: formatCurrency(money.payoutsToPay.total),
            ),
            right: _Stat(
              label: 'Aulas hoje',
              value: summary.lessons.length,
              hint: trialsHint,
              onHintTap: view.onOpenTrials,
            ),
          ),
        ] else
          _StatRow(
            left: _Stat(
              label: 'Aulas hoje',
              value: summary.lessons.length,
              hint: trialsHint,
              onHintTap: view.onOpenTrials,
            ),
            right: null,
          ),
        if (isOwner) ...[
          const _SectionTitle('Precisa de atenção'),
          if (summary.attention.isEmpty)
            const _EmptyCard(
              icon: Icons.check,
              title: 'Tudo em dia',
              hint: 'Nenhuma mensalidade atrasada nem repasse a pagar.',
            )
          else
            _ListCard(
              children: [
                for (final item in summary.attention)
                  _AttentionRow(
                    item: item,
                    onTap: item.kind == AttentionKind.payout ? view.onOpenPayouts : view.onOpenInvoices,
                  ),
              ],
            ),
        ],
        const _SectionTitle('Hoje'),
        if (agenda.isEmpty)
          _EmptyCard(
            icon: Icons.calendar_month,
            title: 'Nenhuma aula hoje',
            hint: 'Quando houver aulas ou aulas experimentais, elas aparecem aqui.',
            action: OutlinedButton(onPressed: view.onOpenAgenda, child: const Text('Abrir agenda')),
          )
        else
          _ListCard(
            children: [
              for (final entry in agenda)
                _AgendaRow(
                  entry: entry,
                  showTeacher: isOwner,
                  onTap: entry.isTrial ? view.onOpenTrials : () => openLesson(entry.lessonId!),
                ),
              TextButton(
                onPressed: view.onOpenAgenda,
                child: Text(isOwner ? 'Ver agenda completa' : 'Ver minha agenda'),
              ),
            ],
          ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
  );
}

class _AlertBanner extends StatelessWidget {
  const _AlertBanner({required this.text, required this.onTap});
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      color: scheme.primary.withValues(alpha: 0.16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.primary.withValues(alpha: 0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$text.', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            FilledButton(onPressed: onTap, child: const Text('Ver mensalidades')),
          ],
        ),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.left, required this.right});
  final Widget left;
  final Widget? right;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: left),
        const SizedBox(width: 12),
        Expanded(child: right ?? const SizedBox()),
      ],
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.hint, this.alert = false, this.onHintTap});
  final String label;
  final int value;
  final String? hint;
  final bool alert;
  final VoidCallback? onHintTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
            Text(
              '$value',
              style: theme.textTheme.headlineLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: alert ? scheme.error : null,
              ),
            ),
            if (hint != null)
              onHintTap == null
                  ? Text(hint!, style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant))
                  : InkWell(
                      onTap: onHintTap,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          hint!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.primary,
                            decoration: TextDecoration.underline,
                            decorationColor: scheme.primary,
                          ),
                        ),
                      ),
                    ),
          ],
        ),
      ),
    );
  }
}

class _ListCard extends StatelessWidget {
  const _ListCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final divider = Divider(height: 1, color: Theme.of(context).colorScheme.outlineVariant);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (i, child) in children.indexed) ...[if (i > 0) divider, child],
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.late});
  final String text;
  final bool late;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = late ? scheme.error : scheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(99)),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: scheme.onSurface, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _AttentionRow extends StatelessWidget {
  const _AttentionRow({required this.item, required this.onTap});
  final AttentionItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final badge = attentionBadge(item);
    final late = item.kind == AttentionKind.overdueInvoice;
    final color = late ? scheme.error : scheme.primary;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(12)),
              child: Icon(late ? Icons.priority_high : Icons.attach_money, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                  Text(
                    '${item.detail} · ${formatCurrency(item.amount)}',
                    style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            if (badge != null) ...[const SizedBox(width: 8), _Pill(text: badge.text, late: badge.late)],
          ],
        ),
      ),
    );
  }
}

class _AgendaRow extends StatelessWidget {
  const _AgendaRow({required this.entry, required this.showTeacher, required this.onTap});
  final AgendaEntry entry;
  final bool showTeacher;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final detail = [entry.detail, if (showTeacher && entry.teacherName != null) entry.teacherName].join(' · ');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            SizedBox(
              width: 52,
              child: Text(
                hourLabel(entry.time),
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(entry.title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                  Text(detail, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
            if (entry.isTrial) ...[const SizedBox(width: 8), const _Pill(text: 'Agendada', late: false)],
          ],
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.icon, required this.title, required this.hint, this.action});
  final IconData icon;
  final String title;
  final String hint;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: scheme.primary),
            ),
            const SizedBox(height: 10),
            Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(
              hint,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            if (action != null) ...[const SizedBox(height: 14), action!],
          ],
        ),
      ),
    );
  }
}
