import 'package:material_ui/material_ui.dart';

import '../api/calendar_api.dart';
import '../api/catalog_api.dart';
import '../api/lessons_api.dart';
import '../domain/access.dart';
import '../domain/calendar.dart';
import '../formatters.dart';
import '../utils.dart';
import 'calendar_entry_sheet.dart';
import 'calendar_filters_sheet.dart';
import 'calendar_views.dart';
import 'holiday_dialog.dart';
import 'lessons_screen.dart';
import 'move_lesson_screen.dart';
import 'slot_form_screen.dart';

const _viewLabels = {
  CalendarView.day: 'Dia',
  CalendarView.week: 'Semana',
  CalendarView.month: 'Mês',
  CalendarView.list: 'Lista',
};

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    super.key,
    required this.access,
    this.loadData = loadCalendarData,
    this.loadSlotFormOptions,
    this.setCancelled = setLessonCancelled,
    this.undoMove = undoLessonMove,
    this.today,
    this.now,
  });

  final Access access;

  final Future<CalendarData> Function(DateTime from, DateTime to) loadData;
  final Future<SlotFormOptions> Function()? loadSlotFormOptions;
  final Future<void> Function(int lessonId, bool cancelled) setCancelled;
  final Future<void> Function(int lessonId) undoMove;
  final DateTime? today;
  final DateTime? now;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late final DateTime _today = dateOnly(widget.today ?? DateTime.now());
  late DateTime _date = _today;
  CalendarView _view = CalendarView.day;
  CalendarFilters _filters = const CalendarFilters();
  CalendarData? _data;
  ({DateTime from, DateTime to})? _dataRange;
  Object? _error;
  bool _loading = true;
  int _request = 0;

  Access get _access => widget.access;
  bool get _canSlots => _access.can('slots_manage');
  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    final range = viewRange(_view, _date);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.loadData(range.from, range.to);
      if (!mounted || request != _request) return;
      setState(() {
        _data = data;
        _dataRange = range;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  void _show({CalendarView? view, DateTime? date}) {
    final next = date == null ? _date : dateOnly(date);
    final nextView = view ?? _view;
    final range = viewRange(nextView, next);
    final covered = _dataRange != null && _dataRange == range && _error == null;
    setState(() {
      _view = nextView;
      _date = next;
    });
    if (!covered) _load();
  }

  Future<void> _pickDate() async {
    final firstDate = DateTime(_today.year - 2);
    final lastDate = DateTime(_today.year + 2, 12, 31);
    final initialDate = _date.isBefore(firstDate)
        ? firstDate
        : (_date.isAfter(lastDate) ? lastDate : _date);
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked != null) _show(date: picked);
  }

  bool _isCovered(DateTime day) {
    final range = _dataRange;
    return range != null && !day.isBefore(range.from) && !day.isAfter(range.to);
  }

  CalendarFilters get _effectiveFilters =>
      _filters.copyWith(showInactive: _access.isOwner && _filters.showInactive);

  List<CalendarEntry> _entriesFor(DateTime day, {bool withFree = true}) {
    final data = _data!;
    final filters = withFree
        ? _effectiveFilters
        : _effectiveFilters.copyWith(showFree: false, showInactive: false);
    return buildEntries(
      day,
      data.lessons,
      data.slots,
      holidays: holidayDates(data.holidays),
      today: _today,
      filters: filters,
      freeOnlyFor: _access.ownTeacherId,
    );
  }

  Map<String, dynamic>? _holidayOf(DateTime day) {
    final date = toDbDate(day);
    return _data!.holidays.where((h) => h['date'] == date).firstOrNull;
  }

  Future<void> _record(Map<String, dynamic> lesson) async {
    final holiday = holidayDates(_data!.holidays).contains(lesson['date']);
    final showTeacher = _access.isOwner || _access.can('agenda_view_others');
    final saved = await openLessonRecord(
      context,
      lesson,
      holiday: holiday,
      showTeacher: showTeacher,
      canMakeup: _access.can('makeup_schedule'),
    );
    if (saved && mounted) _load();
  }

  Future<void> _move(Map<String, dynamic> lesson) async {
    final moved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MoveLessonScreen(
          lesson: lesson,
          rooms: _data!.rooms,
          today: _today,
        ),
      ),
    );
    if (moved == true && mounted) _load();
  }

  Future<void> _openSlotForm({Map<String, dynamic>? slot}) async {
    final saved = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => SlotFormScreen(
          slot: slot,
          teacherId: _access.isOwner ? null : _access.ownTeacherId,
          initialWeekday: slot == null ? slotWeekday(_date) : null,
          loadOptions:
              widget.loadSlotFormOptions ??
              (_access.isOwner ? null : _teacherOptions),
        ),
      ),
    );
    if (saved != null && mounted) _load();
  }

  Future<SlotFormOptions> _teacherOptions() async => [
    [
      {'id': _access.ownTeacherId, 'name': _access.name ?? 'Eu'},
    ],
    await loadRooms(),
  ];

  Future<void> _markHoliday() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => HolidayDialog(date: _date),
    );
    if (saved == true && mounted) _load();
  }

  Future<void> _removeHoliday() async {
    try {
      await deleteHoliday(_date);
      if (mounted) _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  void _openFilters() {
    final data = _data;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => CalendarFiltersSheet(
        filters: _filters,
        teachers: data == null || !_access.can('agenda_view_others')
            ? const []
            : teacherChoices(data.slots, data.lessons),
        canShowInactive: _access.isOwner,
        onChanged: (filters) => setState(() => _filters = filters),
      ),
    );
  }

  void _open(CalendarEntry entry) {
    final ownTeacherId = _access.ownTeacherId;
    final actions = entry is LessonEntry
        ? lessonActions(
            entry,
            can: _access.can,
            ownTeacherId: ownTeacherId,
            now: _now,
          )
        : null;
    final freeSlot = entry is FreeEntry ? entry.slot : null;
    final canEditFree =
        freeSlot != null &&
        _canSlots &&
        (ownTeacherId == null || freeSlot['teacher_id'] == ownTeacherId);

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) {
        Future<String?> afterAction(Future<void> Function() action) async {
          try {
            await action();
          } catch (e) {
            return friendlyError(e);
          }
          if (sheet.mounted) Navigator.of(sheet).pop();
          if (mounted) _load();
          return null;
        }

        return EntrySheet(
          entry: entry,
          today: _today,
          actions: actions,
          canEditFreeSlot: canEditFree,
          onRecord: entry is LessonEntry
              ? () {
                  Navigator.of(sheet).pop();
                  _record(entry.lesson);
                }
              : null,
          onMove: entry is LessonEntry
              ? () {
                  Navigator.of(sheet).pop();
                  _move(entry.lesson);
                }
              : null,
          onToggleCancel: entry is LessonEntry
              ? () => afterAction(
                  () => widget.setCancelled(
                    entry.lesson['id'],
                    entry.lesson['status'] != 'cancelled',
                  ),
                )
              : null,
          onUndoMove: entry is LessonEntry
              ? () => afterAction(() => widget.undoMove(entry.lesson['id']))
              : null,
          onEditSlot: () {
            final slot = freeSlot ?? (entry as LessonEntry).slot;
            Navigator.of(sheet).pop();
            if (slot != null) _openSlotForm(slot: slot);
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_access.isOwner ? 'Aulas e agenda' : 'Minha agenda'),
        actions: [
          IconButton(
            tooltip: 'Filtros',
            onPressed: _data == null ? null : _openFilters,
            icon: Badge(
              isLabelVisible: _filters.hidesSomething,
              smallSize: 8,
              child: const Icon(Icons.filter_list),
            ),
          ),
          IconButton(
            tooltip: 'Ir para uma data',
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_month),
          ),
        ],
      ),
      floatingActionButton: _canSlots
          ? FloatingActionButton(
              tooltip: 'Novo horário',
              onPressed: _data == null ? null : () => _openSlotForm(),
              child: const Icon(Icons.add),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    viewTitle(_view, _date),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  onPressed: () => _show(date: _today),
                  child: const Text('Hoje'),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: 'Período anterior',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => _show(date: shiftView(_view, _date, -1)),
                ),
                const SizedBox(width: 4),
                IconButton.outlined(
                  tooltip: 'Próximo período',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => _show(date: shiftView(_view, _date, 1)),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                for (final (i, entry) in _viewLabels.entries.indexed) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(child: _viewButton(entry.key, entry.value)),
                ],
              ],
            ),
          ),
          if (_loading && _data != null)
            const LinearProgressIndicator(minHeight: 2),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _viewButton(CalendarView view, String label) {
    final selected = _view == view;
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
      padding: const WidgetStatePropertyAll(EdgeInsets.zero),
    );
    return Semantics(
      selected: selected,
      child: selected
          ? FilledButton(
              style: style,
              onPressed: () => _show(view: view),
              child: Text(label),
            )
          : OutlinedButton(
              style: style,
              onPressed: () => _show(view: view),
              child: Text(label),
            ),
    );
  }

  Widget _body() {
    if (_error != null) return LoadError(error: _error, onRetry: _load);
    if (_data == null || !_isCovered(_date)) {
      return const Center(child: CircularProgressIndicator());
    }
    switch (_view) {
      case CalendarView.day:
        return Column(
          children: [
            _holidayBar(const EdgeInsets.fromLTRB(16, 0, 16, 4)),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, _canSlots ? 88 : 16),
                child: DayTimeline(
                  key: ValueKey(toDbDate(_date)),
                  day: _date,
                  entries: _entriesFor(_date),
                  today: _today,
                  now: widget.now,
                  onTap: _open,
                ),
              ),
            ),
          ],
        );
      case CalendarView.week:
        return _scroll([
          WeekList(
            days: weekDaysOf(_date),
            entriesFor: _entriesFor,
            holidays: holidayDates(_data!.holidays),
            today: _today,
            onTap: _open,
            onOpenDay: (day) => _show(view: CalendarView.day, date: day),
          ),
        ]);
      case CalendarView.month:
        return _scroll([
          MonthGrid(
            month: _date,
            selected: _date,
            today: _today,
            hasClasses: (day) => dayHasClasses(day, _data!.slots),
            onPick: (day) => _show(date: day),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 16, 0, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    dayHeading(_date),
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                if (!sameDay(_date, _today))
                  TextButton(
                    onPressed: () => _show(date: _today),
                    child: const Text('Hoje'),
                  ),
              ],
            ),
          ),
          EntryRows(
            entries: _entriesFor(_date),
            today: _today,
            onTap: _open,
            emptyText: 'Nenhuma aula neste dia.',
          ),
        ]);
      case CalendarView.list:
        return _scroll([
          _holidayBar(EdgeInsets.zero),
          const SizedBox(height: 8),
          EntryRows(
            entries: _entriesFor(_date, withFree: false),
            today: _today,
            onTap: _open,
            emptyText: 'Nenhuma aula neste dia.',
            showSituation: true,
          ),
        ]);
    }
  }

  Widget _scroll(List<Widget> children) => RefreshIndicator(
    onRefresh: _load,
    child: ListView(
      padding: EdgeInsets.fromLTRB(16, 4, 16, _canSlots ? 96 : 24),
      children: children,
    ),
  );

  Widget _holidayBar(EdgeInsets padding) {
    final holiday = _holidayOf(_date);
    if (holiday != null) {
      return Padding(
        padding: padding,
        child: HolidayCard(
          holiday: holiday,
          onRemove: _access.isOwner ? _removeHoliday : null,
        ),
      );
    }
    if (!_access.isOwner) return const SizedBox.shrink();
    return Padding(
      padding: padding,
      child: Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: _markHoliday,
          icon: const Icon(Icons.celebration),
          label: const Text('Marcar feriado'),
        ),
      ),
    );
  }
}
