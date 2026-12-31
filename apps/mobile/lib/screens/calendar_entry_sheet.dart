import 'package:material_ui/material_ui.dart';

import '../domain/agenda.dart';
import '../domain/calendar.dart';
import '../domain/slots.dart';
import '../formatters.dart';

/// Runs an action of the sheet and returns the error to show, or null when it worked.
typedef SheetAction = Future<String?> Function();

class EntrySheet extends StatefulWidget {
  const EntrySheet({
    super.key,
    required this.entry,
    required this.today,
    required this.actions,
    this.canEditFreeSlot = false,
    this.onRecord,
    this.onMove,
    this.onToggleCancel,
    this.onUndoMove,
    this.onEditSlot,
  });

  final CalendarEntry entry;
  final DateTime today;

  /// Null for a free slot.
  final LessonActions? actions;
  final bool canEditFreeSlot;
  final VoidCallback? onRecord;
  final VoidCallback? onMove;
  final SheetAction? onToggleCancel;
  final SheetAction? onUndoMove;
  final VoidCallback? onEditSlot;

  @override
  State<EntrySheet> createState() => _EntrySheetState();
}

class _EntrySheetState extends State<EntrySheet> {
  bool _busy = false;
  String? _error;

  Future<void> _run(SheetAction action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final failure = await action();
    if (mounted) {
      setState(() {
        _busy = false;
        _error = failure;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: switch (entry) {
          LessonEntry() => _lesson(context, entry),
          FreeEntry() => _free(context, entry),
        },
      ),
    );
  }

  Widget _meta(BuildContext context, IconData icon, Widget child) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Icon(
          icon,
          size: 20,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 10),
        Expanded(child: child),
      ],
    ),
  );

  Widget _header(BuildContext context, String title, String subtitle) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _note(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String text,
    List<Widget> children = const [],
  }) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _lesson(BuildContext context, LessonEntry entry) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final lesson = entry.lesson;
    final slot = entry.slot;
    final actions = widget.actions!;
    final cancelled = lesson['status'] == 'cancelled';
    final situation = lessonSituation(lesson, widget.today);
    final group =
        slot?['kind'] == 'group' || lessonStudentNames(lesson).length > 1;
    final needsRecord = situation == 'A registrar';
    final movedTo = lesson['moved_to_date'] as String?;
    final movedFrom = lesson['moved_from_date'] as String?;
    final makeupFor = lesson['makeup_for']?['date'] as String?;

    String dateLabel(String iso) => dayHeading(DateTime.parse(iso));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(
          context,
          lessonTitle(lesson),
          '${dayHeading(entry.date)} · ${entry.startTime} a ${endTimeOf(entry.startTime, entry.durationMin)}',
        ),
        _meta(context, Icons.person_outline, Text(lesson['teacher']['name'])),
        _meta(
          context,
          Icons.meeting_room_outlined,
          Text(
            '${lesson['room']['name']} · ${slot != null ? slotKindLabel(slot) : (group ? 'Grupo' : 'Individual')}',
          ),
        ),
        _meta(
          context,
          Icons.groups_outlined,
          Align(
            alignment: Alignment.centerLeft,
            child: Chip(label: Text(situation)),
          ),
        ),
        const SizedBox(height: 8),
        if (actions.record && movedTo == null)
          needsRecord
              ? FilledButton(
                  onPressed: _busy ? null : widget.onRecord,
                  child: const Text('Registrar aula'),
                )
              : OutlinedButton(
                  onPressed: _busy ? null : widget.onRecord,
                  child: const Text('Registrar aula'),
                ),
        if (actions.move || actions.cancel) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              if (actions.move)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : widget.onMove,
                    icon: const Icon(Icons.arrow_forward),
                    label: const Text('Mover só esta'),
                  ),
                ),
              if (actions.move && actions.cancel) const SizedBox(width: 10),
              if (actions.cancel)
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: cancelled ? null : scheme.error,
                    ),
                    onPressed: _busy
                        ? null
                        : () => _run(widget.onToggleCancel!),
                    child: Text(
                      cancelled ? 'Reativar aula' : 'Cancelar só esta',
                    ),
                  ),
                ),
            ],
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(
            _error!,
            style: theme.textTheme.bodyMedium?.copyWith(color: scheme.error),
          ),
        ],
        if (movedTo != null)
          _note(
            context,
            icon: Icons.event_repeat,
            title: 'Aula movida',
            text:
                'Esta aula foi para ${dateLabel(movedTo)}. O horário fixo não muda.',
            children: [
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _run(widget.onUndoMove!),
                icon: const Icon(Icons.undo),
                label: const Text('Desfazer e manter neste dia'),
              ),
            ],
          )
        else if (movedFrom != null)
          _note(
            context,
            icon: Icons.event_repeat,
            title: 'Aula movida, só neste dia',
            text: 'Era ${dateLabel(movedFrom)}. O horário fixo não muda.',
            children: [
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _run(widget.onUndoMove!),
                icon: const Icon(Icons.undo),
                label: const Text('Voltar para o dia original'),
              ),
            ],
          )
        else if (makeupFor != null)
          _note(
            context,
            icon: Icons.event_available,
            title: 'Aula avulsa, só neste dia',
            text:
                'Reposição da aula de ${shortDateFormat.format(DateTime.parse(makeupFor))}. O horário fixo não muda.',
          )
        else
          _note(
            context,
            icon: Icons.repeat,
            title: 'Faz parte do horário fixo',
            text: slot != null
                ? '${slotRule(slot)}. Mudar o horário fixo vale para todas as semanas daqui para frente.'
                : 'Esta aula veio de um horário fixo que já mudou. Veja o horário no calendário.',
            children: [
              if (slot != null && actions.editSlot) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _busy ? null : widget.onEditSlot,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Editar horário fixo'),
                ),
              ],
            ],
          ),
      ],
    );
  }

  Widget _free(BuildContext context, FreeEntry entry) {
    final slot = entry.slot;
    final active = slot['active'] == true;
    final taken = takenSpots(slot);
    final spots = slot['kind'] == 'group'
        ? '$taken de ${slot['capacity']} vagas'
        : (taken == 0 ? 'Livre' : 'Ocupado');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(
          context,
          active ? 'Horário livre' : 'Horário desativado',
          slotRule(slot),
        ),
        _meta(context, Icons.person_outline, Text(slot['teacher']['name'])),
        _meta(
          context,
          Icons.meeting_room_outlined,
          Text(
            '${slot['room']['name']} · ${slot['kind'] == 'group' ? 'Grupo' : 'Individual'}',
          ),
        ),
        _meta(
          context,
          Icons.groups_outlined,
          Align(
            alignment: Alignment.centerLeft,
            child: Chip(label: Text(active ? spots : 'Desativado')),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          active
              ? 'Sem aluno, o horário não vira aula: aparece tracejado até alguém ser matriculado.'
              : 'Horário desativado não gera aulas. Ligue "Horário ativo" para voltar a usá-lo.',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        if (widget.canEditFreeSlot) ...[
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: widget.onEditSlot,
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Editar horário'),
          ),
        ],
      ],
    );
  }
}
