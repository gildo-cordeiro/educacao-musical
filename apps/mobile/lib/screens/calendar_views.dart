import 'package:material_ui/material_ui.dart';

import '../domain/calendar.dart';
import '../formatters.dart';

typedef EntryTap = void Function(CalendarEntry entry);

class EntryStyle {
  const EntryStyle({
    required this.background,
    required this.foreground,
    this.dashed = false,
    this.strike = false,
  });

  final Color background;
  final Color foreground;
  final bool dashed;
  final bool strike;
}

bool lessonIsGone(Map<String, dynamic> lesson) =>
    lesson['status'] == 'cancelled' || lesson['moved_to_date'] != null;

bool lessonIsStandalone(Map<String, dynamic> lesson) =>
    lesson['makeup_for'] != null || lesson['moved_from_date'] != null;

EntryStyle entryStyle(ColorScheme scheme, CalendarEntry entry) =>
    switch (entry) {
      FreeEntry(:final slot) when slot['active'] == true => EntryStyle(
        background: scheme.primary.withValues(alpha: 0.1),
        foreground: scheme.primary,
        dashed: true,
      ),
      FreeEntry() => EntryStyle(
        background: Colors.transparent,
        foreground: scheme.onSurfaceVariant,
        dashed: true,
      ),
      LessonEntry(:final lesson) when lessonIsGone(lesson) => EntryStyle(
        background: scheme.surfaceContainerHighest,
        foreground: scheme.onSurfaceVariant,
        strike: true,
      ),
      LessonEntry(:final lesson) when lessonIsStandalone(lesson) => EntryStyle(
        background: scheme.tertiary,
        foreground: scheme.onTertiary,
      ),
      LessonEntry() => EntryStyle(
        background: scheme.primary,
        foreground: scheme.onPrimary,
      ),
    };

String entryTitle(CalendarEntry entry) => switch (entry) {
  LessonEntry(:final lesson) => lessonTitle(lesson),
  FreeEntry(:final slot) => slot['active'] == true ? 'Livre' : 'Desativado',
};

String entryCaption(CalendarEntry entry) {
  final (room, teacher) = switch (entry) {
    LessonEntry(:final lesson) => (
      lesson['room']['name'],
      lesson['teacher']['name'],
    ),
    FreeEntry(:final slot) => (slot['room']['name'], slot['teacher']['name']),
  };
  return '$room · ${firstName(teacher as String)}';
}

String _semantics(CalendarEntry entry) =>
    '${entryTitle(entry)}, ${entry.startTime} às ${endTimeOf(entry.startTime, entry.durationMin)}, ${entryCaption(entry)}';

class _DashedBorder extends CustomPainter {
  const _DashedBorder(this.color, this.radius);

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 8) {
        canvas.drawPath(metric.extractPath(d, d + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) =>
      old.color != color || old.radius != radius;
}

class _Block extends StatelessWidget {
  const _Block({required this.entry, required this.onTap});

  final CalendarEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = entryStyle(theme.colorScheme, entry);
    final text = theme.textTheme.bodySmall!.copyWith(color: style.foreground);
    final decoration = style.strike ? TextDecoration.lineThrough : null;
    final fixed =
        entry is LessonEntry &&
        (entry as LessonEntry).slot != null &&
        !lessonIsStandalone((entry as LessonEntry).lesson);
    return Semantics(
      button: true,
      label: _semantics(entry),
      excludeSemantics: true,
      child: CustomPaint(
        foregroundPainter: style.dashed
            ? _DashedBorder(style.foreground, 10)
            : null,
        child: Material(
          color: style.background,
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
              child: Stack(
                children: [
                  SingleChildScrollView(
                    physics: const NeverScrollableScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entryTitle(entry),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall!.copyWith(
                            color: style.foreground,
                            fontWeight: FontWeight.w600,
                            decoration: decoration,
                          ),
                        ),
                        Text(
                          entryCaption(entry),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.copyWith(decoration: decoration),
                        ),
                      ],
                    ),
                  ),
                  if (fixed)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Icon(
                        Icons.repeat,
                        size: 14,
                        color: style.foreground,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One day as a timeline: an hour grid with the entries placed side by side when they overlap.
class DayTimeline extends StatefulWidget {
  const DayTimeline({
    super.key,
    required this.day,
    required this.entries,
    required this.today,
    required this.onTap,
    this.now,
  });

  final DateTime day;
  final List<CalendarEntry> entries;
  final DateTime today;
  final EntryTap onTap;

  /// Tests pass a fixed clock here.
  final DateTime? now;

  static const hourHeight = 76.0;
  static const hourColumn = 52.0;

  @override
  State<DayTimeline> createState() => _DayTimelineState();
}

class _DayTimelineState extends State<DayTimeline> {
  late final ScrollController _controller;

  (int, int) get _bounds => hourBounds(widget.entries);

  @override
  void initState() {
    super.initState();
    final now = widget.now ?? DateTime.now();
    final (from, _) = _bounds;
    final focus = widget.entries.isEmpty
        ? (sameDay(widget.day, widget.today) ? now.hour : from)
        : widget.entries
                  .map((e) => e.startMinutes)
                  .reduce((a, b) => a < b ? a : b) ~/
              60;
    final offset = ((focus - from - 0.5) * DayTimeline.hourHeight).clamp(
      0.0,
      double.infinity,
    );
    _controller = ScrollController(initialScrollOffset: offset);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (from, to) = _bounds;
    final placed = placeEntries(widget.entries);
    final height = (to - from) * DayTimeline.hourHeight + 24;
    final now = widget.now ?? DateTime.now();
    final nowMinutes = now.hour * 60 + now.minute;
    final showNow =
        sameDay(widget.day, now) &&
        nowMinutes >= from * 60 &&
        nowMinutes <= to * 60;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        controller: _controller,
        child: SizedBox(
          height: height,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth - DayTimeline.hourColumn - 8;
              return Stack(
                children: [
                  for (var h = from; h <= to; h++)
                    Positioned(
                      top: 12 + (h - from) * DayTimeline.hourHeight,
                      left: 0,
                      right: 0,
                      child: Row(
                        children: [
                          SizedBox(
                            width: DayTimeline.hourColumn,
                            child: Text(
                              formatHourMinute(h % 24, 0),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Divider(
                              height: 1,
                              color: scheme.outlineVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  for (final item in placed)
                    Positioned(
                      top:
                          12 +
                          (item.entry.startMinutes - from * 60) *
                              DayTimeline.hourHeight /
                              60 +
                          2,
                      height:
                          item.entry.durationMin * DayTimeline.hourHeight / 60 -
                          4,
                      left:
                          DayTimeline.hourColumn +
                          item.column * width / item.columns +
                          2,
                      width: width / item.columns - 4,
                      child: _Block(
                        entry: item.entry,
                        onTap: () => widget.onTap(item.entry),
                      ),
                    ),
                  if (showNow)
                    Positioned(
                      top:
                          12 +
                          (nowMinutes - from * 60) *
                              DayTimeline.hourHeight /
                              60,
                      left: DayTimeline.hourColumn - 4,
                      right: 0,
                      child: IgnorePointer(
                        child: Row(
                          children: [
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: scheme.onSurface,
                                shape: BoxShape.circle,
                              ),
                              child: const SizedBox(width: 8, height: 8),
                            ),
                            Expanded(
                              child: Container(
                                height: 2,
                                color: scheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A row of the day's agenda: time, who and where, and what state it is in.
class EntryRow extends StatelessWidget {
  const EntryRow({
    super.key,
    required this.entry,
    required this.today,
    required this.onTap,
    this.showSituation = false,
  });

  final CalendarEntry entry;
  final DateTime today;
  final EntryTap onTap;

  /// The list view names every lesson's state; the other views only call out the unusual ones.
  final bool showSituation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final style = entryStyle(theme.colorScheme, entry);
    final gone =
        entry is LessonEntry && lessonIsGone((entry as LessonEntry).lesson);
    final free = entry is FreeEntry;
    final title = switch (entry) {
      FreeEntry(:final slot) =>
        slot['active'] == true ? 'Horário livre' : 'Horário desativado',
      LessonEntry(:final lesson) => lessonTitle(lesson),
    };
    final badge = _badge();
    return Semantics(
      button: true,
      label: _semantics(entry),
      excludeSemantics: true,
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        color: free ? style.background.withValues(alpha: 0.06) : null,
        child: InkWell(
          onTap: () => onTap(entry),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                SizedBox(
                  width: 56,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.startTime,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${entry.durationMin} min',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: free ? style.foreground : null,
                          decoration: gone ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      Text(
                        entryCaption(entry),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (badge != null)
                  Chip(label: Text(badge), visualDensity: VisualDensity.compact)
                else if (entry is LessonEntry &&
                    (entry as LessonEntry).slot != null &&
                    !lessonIsStandalone((entry as LessonEntry).lesson))
                  Icon(
                    Icons.repeat,
                    size: 20,
                    color: scheme.onSurfaceVariant,
                    semanticLabel: 'Horário fixo',
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String? _badge() => switch (entry) {
    FreeEntry(:final slot) => slot['active'] == true ? 'Livre' : 'Desativado',
    LessonEntry(:final lesson) when lessonIsGone(lesson) =>
      lesson['moved_to_date'] != null ? 'Movida' : 'Cancelada',
    LessonEntry(:final lesson) when lesson['makeup_for'] != null =>
      showSituation ? lessonSituation(lesson, today) : 'Reposição',
    LessonEntry(:final lesson) when lesson['moved_from_date'] != null =>
      showSituation ? lessonSituation(lesson, today) : 'Movida',
    LessonEntry(:final lesson) =>
      showSituation ? lessonSituation(lesson, today) : null,
  };
}

class EntryRows extends StatelessWidget {
  const EntryRows({
    super.key,
    required this.entries,
    required this.today,
    required this.onTap,
    required this.emptyText,
    this.showSituation = false,
  });

  final List<CalendarEntry> entries;
  final DateTime today;
  final EntryTap onTap;
  final String emptyText;
  final bool showSituation;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          emptyText,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      );
    }
    final sorted = [...entries]..sort(compareEntries);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, entry) in sorted.indexed) ...[
          if (i > 0) const SizedBox(height: 8),
          EntryRow(
            entry: entry,
            today: today,
            onTap: onTap,
            showSituation: showSituation,
          ),
        ],
      ],
    );
  }
}

/// The week as seven stacked days, the way a phone reads best.
class WeekList extends StatelessWidget {
  const WeekList({
    super.key,
    required this.days,
    required this.entriesFor,
    required this.holidays,
    required this.today,
    required this.onTap,
    required this.onOpenDay,
  });

  final List<DateTime> days;
  final List<CalendarEntry> Function(DateTime day) entriesFor;
  final Set<String> holidays;
  final DateTime today;
  final EntryTap onTap;
  final void Function(DateTime day) onOpenDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final day in days) ...[
          Semantics(
            button: true,
            label: 'Abrir ${dayHeading(day)}',
            excludeSemantics: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => onOpenDay(day),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                child: Row(
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: sameDay(day, today) ? scheme.primary : null,
                        shape: BoxShape.circle,
                      ),
                      child: SizedBox(
                        width: 32,
                        height: 32,
                        child: Center(
                          child: Text(
                            '${day.day}',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: sameDay(day, today)
                                  ? scheme.onPrimary
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      [
                        weekdayName(slotWeekday(day)),
                        if (sameDay(day, today)) 'hoje',
                        if (holidays.contains(toDbDate(day))) 'feriado',
                      ].join(' · '),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          EntryRows(
            entries: entriesFor(day),
            today: today,
            onTap: onTap,
            emptyText: 'Sem aulas neste dia.',
          ),
        ],
      ],
    );
  }
}

/// The month as a calendar with a dot on the days that have classes.
class MonthGrid extends StatelessWidget {
  const MonthGrid({
    super.key,
    required this.month,
    required this.selected,
    required this.today,
    required this.hasClasses,
    required this.onPick,
  });

  final DateTime month;
  final DateTime selected;
  final DateTime today;
  final bool Function(DateTime day) hasClasses;
  final void Function(DateTime day) onPick;

  static const _initials = ['S', 'T', 'Q', 'Q', 'S', 'S', 'D'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final days = monthGridDays(month);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 10, 6, 6),
        child: Column(
          children: [
            Row(
              children: [
                for (final letter in _initials)
                  Expanded(
                    child: ExcludeSemantics(
                      child: Center(
                        child: Text(
                          letter,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            for (var week = 0; week < days.length ~/ 7; week++)
              Row(
                children: [
                  for (final day in days.sublist(week * 7, week * 7 + 7))
                    Expanded(
                      child: _DayCell(
                        day: day,
                        inMonth: day.month == month.month,
                        isToday: sameDay(day, today),
                        isSelected: sameDay(day, selected),
                        dot: hasClasses(day),
                        onTap: () => onPick(day),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.inMonth,
    required this.isToday,
    required this.isSelected,
    required this.dot,
    required this.onTap,
  });

  final DateTime day;
  final bool inMonth;
  final bool isToday;
  final bool isSelected;
  final bool dot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final filled = isSelected;
    final color = filled
        ? scheme.onPrimary
        : (inMonth ? scheme.onSurface : scheme.onSurfaceVariant);
    return Semantics(
      button: true,
      selected: isSelected,
      label:
          '${dayHeading(day)}${isToday ? ', hoje' : ''}${dot ? ', com aulas' : ''}',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: SizedBox(
          height: 48,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: filled ? scheme.primary : null,
                  shape: BoxShape.circle,
                  border: isToday && !filled
                      ? Border.all(color: scheme.primary, width: 1.5)
                      : null,
                ),
                child: SizedBox(
                  width: 34,
                  height: 34,
                  child: Center(
                    child: Text(
                      '${day.day}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: color,
                        fontWeight: filled || isToday
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 6,
                child: dot
                    ? DecoratedBox(
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          shape: BoxShape.circle,
                        ),
                        child: const SizedBox(width: 5, height: 5),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
