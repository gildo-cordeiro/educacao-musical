import 'package:material_ui/material_ui.dart';

import '../api/catalog_api.dart';
import '../api/schedule_api.dart';
import '../api/teachers_api.dart';
import '../domain/agenda.dart';
import '../formatters.dart';
import '../utils.dart';
import 'slot_form_screen.dart';

/// Active slots, teachers and rooms, in that order. A teacher only needs the slots.
typedef AgendaData = List<List<Map<String, dynamic>>>;

enum AgendaFilter { teacher, room }

/// The week as a grid, one column per day. The owner picks a teacher or a room and can add or edit slots;
/// a teacher sees only their own slots.
class AgendaScreen extends StatefulWidget {
  const AgendaScreen({super.key, required this.isOwner, this.loadData, this.loadSlotFormOptions});
  final bool isOwner;

  /// Tests pass fakes here.
  final Future<AgendaData> Function()? loadData;
  final Future<SlotFormOptions> Function()? loadSlotFormOptions;

  @override
  State<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends State<AgendaScreen> {
  late Future<AgendaData> _data;
  AgendaFilter _filter = AgendaFilter.teacher;
  int? _teacherId;
  int? _roomId;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _data = widget.loadData?.call() ?? _loadFromApi();
    });
  }

  Future<AgendaData> _loadFromApi() async {
    final slots = loadSlots().then((all) => [for (final s in all) if (s['active'] == true) s]);
    if (!widget.isOwner) return [await slots, const [], const []];
    return Future.wait([
      slots,
      loadTeachers().then((all) => [for (final t in all) if (t['active'] == true) t]),
      loadRooms(),
    ]);
  }

  Future<void> _openForm({Map<String, dynamic>? slot, int? weekday, int? hour}) async {
    final saved = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => SlotFormScreen(
          slot: slot,
          initialWeekday: weekday,
          initialStartTime: hour == null ? null : formatHourMinute(hour, 0),
          initialTeacherId: _filter == AgendaFilter.teacher ? _teacherId : null,
          initialRoomId: _filter == AgendaFilter.room ? _roomId : null,
          loadOptions: widget.loadSlotFormOptions,
        ),
      ),
    );
    if (saved != null && mounted) _reload();
  }

  void _showDetails(Map<String, dynamic> slot) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => _SlotDetails(
        slot: slot,
        onEdit: widget.isOwner
            ? () {
                Navigator.of(sheetContext).pop();
                _openForm(slot: slot);
              }
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.isOwner ? 'Agenda' : 'Minha agenda')),
      body: FutureBuilder<AgendaData>(
        future: _data,
        builder: (context, snap) {
          if (snap.hasError) return const Center(child: Text(loadErrorMessage));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final [slots, teachers, rooms] = snap.data!;
          if (!widget.isOwner) {
            return slots.isEmpty
                ? const Center(child: Text('Você ainda não tem horários.'))
                : Column(
                    children: [
                      const _Legend(),
                      Expanded(child: _WeekGrid(slots: slots, caption: _roomName, onSlotTap: _showDetails)),
                    ],
                  );
          }
          return _ownerView(slots, _withSlotTeachers(teachers, slots), rooms);
        },
      ),
    );
  }

  /// An inactive teacher can still have active slots; they must stay reachable in the filter.
  List<Map<String, dynamic>> _withSlotTeachers(List<Map<String, dynamic>> teachers, List<Map<String, dynamic>> slots) {
    final byId = {for (final t in teachers) t['id'] as int: t['name'] as String};
    for (final s in slots) {
      byId.putIfAbsent(s['teacher_id'] as int, () => s['teacher']['name'] as String);
    }
    return [
      for (final e in byId.entries) {'id': e.key, 'name': e.value},
    ]..sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));
  }

  Widget _ownerView(
    List<Map<String, dynamic>> slots,
    List<Map<String, dynamic>> teachers,
    List<Map<String, dynamic>> rooms,
  ) {
    final byTeacher = _filter == AgendaFilter.teacher;
    final options = byTeacher ? teachers : rooms;
    final current = byTeacher ? _teacherId : _roomId;
    final selected = options.any((o) => o['id'] == current) ? current : options.firstOrNull?['id'] as int?;
    if (byTeacher) {
      _teacherId = selected;
    } else {
      _roomId = selected;
    }
    final shown = slots.where((s) => s[byTeacher ? 'teacher_id' : 'room_id'] == selected).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SegmentedButton<AgendaFilter>(
                segments: const [
                  ButtonSegment(value: AgendaFilter.teacher, label: Text('Professor'), icon: Icon(Icons.school)),
                  ButtonSegment(value: AgendaFilter.room, label: Text('Sala'), icon: Icon(Icons.meeting_room)),
                ],
                selected: {_filter},
                onSelectionChanged: (v) => setState(() => _filter = v.first),
              ),
              if (options.isNotEmpty)
                DropdownButton<int>(
                  value: selected,
                  items: [
                    for (final o in options)
                      DropdownMenuItem(
                        value: o['id'] as int,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 200),
                          child: Text(o['name'], overflow: TextOverflow.ellipsis),
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => byTeacher ? _teacherId = v : _roomId = v),
                ),
            ],
          ),
        ),
        const _Legend(),
        Expanded(
          child: options.isEmpty
              ? Center(child: Text(byTeacher ? 'Nenhum professor cadastrado.' : 'Nenhuma sala cadastrada.'))
              : _WeekGrid(
                  slots: shown,
                  caption: byTeacher ? _roomName : _teacherName,
                  onSlotTap: _showDetails,
                  onFreeTap: (weekday, hour) => _openForm(weekday: weekday, hour: hour),
                ),
        ),
      ],
    );
  }
}

String _roomName(Map<String, dynamic> slot) => slot['room']['name'];
String _teacherName(Map<String, dynamic> slot) => slot['teacher']['name'];

class _WeekGrid extends StatelessWidget {
  const _WeekGrid({required this.slots, required this.caption, required this.onSlotTap, this.onFreeTap});
  final List<Map<String, dynamic>> slots;

  /// What the slot block names besides its students: the room when looking at a teacher, and the other way round.
  final String Function(Map<String, dynamic>) caption;
  final void Function(Map<String, dynamic>) onSlotTap;
  final void Function(int weekday, int hour)? onFreeTap;

  static const _hourHeight = 84.0;
  static const _hourColumnWidth = 44.0;
  static const _minDayWidth = 92.0;
  static const _headerHeight = 32.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final days = agendaWeekdays(slots);
    final (firstHour, lastHour) = agendaHours(slots);
    final hours = [for (var h = firstHour; h < lastHour; h++) h];

    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth - _hourColumnWidth - 12;
        final dayWidth = available / days.length < _minDayWidth ? _minDayWidth : available / days.length;
        final line = BorderSide(color: scheme.outlineVariant);

        Widget dayColumn(int weekday) => SizedBox(
          width: dayWidth,
          height: hours.length * _hourHeight,
          child: Stack(
            children: [
              for (final (i, hour) in hours.indexed)
                Positioned(
                  top: i * _hourHeight,
                  left: 0,
                  right: 0,
                  height: _hourHeight,
                  child: InkWell(
                    onTap: onFreeTap == null ? null : () => onFreeTap!(weekday, hour),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(top: line, left: line),
                      ),
                    ),
                  ),
                ),
              for (final slot in slots.where((s) => s['weekday'] == weekday))
                Positioned(
                  top: (minutesOfDay(slot['start_time']) - firstHour * 60) * _hourHeight / 60,
                  height: ((slot['duration_min'] as int?) ?? 60) * _hourHeight / 60,
                  left: 2,
                  right: 2,
                  child: _SlotBlock(slot: slot, caption: caption(slot), onTap: () => onSlotTap(slot)),
                ),
            ],
          ),
        );

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(right: 12),
          child: SizedBox(
            width: _hourColumnWidth + dayWidth * days.length,
            child: Column(
              children: [
                SizedBox(
                  height: _headerHeight,
                  child: Row(
                    children: [
                      const SizedBox(width: _hourColumnWidth),
                      for (final d in days)
                        SizedBox(
                          width: dayWidth,
                          child: Center(
                            child: Text(
                              weekdayName(d).substring(0, 3),
                              style: textTheme.titleSmall?.copyWith(color: scheme.primary, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: _hourColumnWidth,
                          child: Column(
                            children: [
                              for (final h in hours)
                                SizedBox(
                                  height: _hourHeight,
                                  child: Align(
                                    alignment: Alignment.topCenter,
                                    child: Text(
                                      formatHourMinute(h, 0),
                                      style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        for (final d in days) dayColumn(d),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Background and text colors of a slot block by status, all from the theme.
(Color, Color) slotColors(ColorScheme scheme, SlotStatus status) => switch (status) {
  SlotStatus.free => (scheme.surfaceContainerHigh, scheme.onSurfaceVariant),
  SlotStatus.individual => (scheme.primaryContainer, scheme.onPrimaryContainer),
  SlotStatus.groupOpen => (scheme.secondaryContainer, scheme.onSecondaryContainer),
  SlotStatus.groupFull => (scheme.secondary, scheme.onSecondary),
};

class _Legend extends StatelessWidget {
  const _Legend();

  static const _items = [
    (SlotStatus.free, 'Livre'),
    (SlotStatus.individual, 'Individual'),
    (SlotStatus.groupOpen, 'Grupo com vagas'),
    (SlotStatus.groupFull, 'Grupo lotado'),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Wrap(
        spacing: 12,
        runSpacing: 4,
        children: [
          for (final (status, label) in _items)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: slotColors(scheme, status).$1,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: scheme.outline),
                  ),
                  child: const SizedBox(width: 14, height: 14),
                ),
                const SizedBox(width: 4),
                Text(label, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
        ],
      ),
    );
  }
}

class _SlotBlock extends StatelessWidget {
  const _SlotBlock({required this.slot, required this.caption, required this.onTap});
  final Map<String, dynamic> slot;
  final String caption;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (background, foreground) = slotColors(scheme, slotStatus(slot));
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(color: foreground);
    final instruments = slotInstruments(slot);
    final students = slotStudents(slot);
    final group = slot['kind'] == 'group';

    Widget line(String text, {FontWeight? weight}) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style?.copyWith(fontWeight: weight),
    );

    return Material(
      color: background,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
          // Large system fonts can need more than an hour's height; the block then cuts the text instead of overflowing.
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(group ? Icons.groups : Icons.person, size: 14, color: foreground),
                    const SizedBox(width: 4),
                    Expanded(
                      child: line(
                        group
                            ? '${formatDbTime(slot['start_time'])} · ${students.length}/${slot['capacity']}'
                            : formatDbTime(slot['start_time']),
                        weight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                line(instruments.isEmpty ? 'Livre' : instruments.join(', ')),
                if (students.isNotEmpty) line(students.join(', ')),
                line(caption),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SlotDetails extends StatelessWidget {
  const _SlotDetails({required this.slot, this.onEdit});
  final Map<String, dynamic> slot;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final instruments = slotInstruments(slot);
    final students = slotStudents(slot);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(formatSlotTime(slot), style: textTheme.titleLarge),
            const SizedBox(height: 8),
            Text('${slot['teacher']['name']} · ${slot['room']['name']}'),
            Text(slotKindLabel(slot)),
            if (instruments.isNotEmpty) Text(instruments.join(', ')),
            const SizedBox(height: 8),
            Text(students.isEmpty ? 'Nenhum aluno neste horário.' : students.join('\n')),
            if (onEdit != null) ...[
              const SizedBox(height: 16),
              FilledButton.icon(onPressed: onEdit, icon: const Icon(Icons.edit), label: const Text('Editar horário')),
            ],
          ],
        ),
      ),
    );
  }
}
