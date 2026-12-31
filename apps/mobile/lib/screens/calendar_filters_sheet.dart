import 'package:material_ui/material_ui.dart';

import '../domain/calendar.dart';

/// What the calendar shows. Every change applies at once through [onChanged].
class CalendarFiltersSheet extends StatefulWidget {
  const CalendarFiltersSheet({
    super.key,
    required this.filters,
    required this.teachers,
    required this.canShowInactive,
    required this.onChanged,
  });

  final CalendarFilters filters;

  /// Only listed when there is more than one teacher to choose from.
  final List<TeacherChoice> teachers;
  final bool canShowInactive;
  final void Function(CalendarFilters filters) onChanged;

  @override
  State<CalendarFiltersSheet> createState() => _CalendarFiltersSheetState();
}

class _CalendarFiltersSheetState extends State<CalendarFiltersSheet> {
  late CalendarFilters _filters = widget.filters;

  void _set(CalendarFilters filters) {
    setState(() => _filters = filters);
    widget.onChanged(filters);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heading = theme.textTheme.titleSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Filtros',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            if (widget.teachers.length > 1) ...[
              const SizedBox(height: 12),
              Text('Professores', style: heading),
              for (final teacher in widget.teachers)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(teacher.name),
                  value: !_filters.hiddenTeachers.contains(teacher.id),
                  onChanged: (shown) {
                    final hidden = {..._filters.hiddenTeachers};
                    if (shown == true) {
                      hidden.remove(teacher.id);
                    } else {
                      hidden.add(teacher.id);
                    }
                    _set(_filters.copyWith(hiddenTeachers: hidden));
                  },
                ),
            ],
            const SizedBox(height: 12),
            Text('Mostrar', style: heading),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Horários livres'),
              value: _filters.showFree,
              onChanged: (v) => _set(_filters.copyWith(showFree: v)),
            ),
            if (widget.canShowInactive)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Horários desativados'),
                value: _filters.showInactive,
                onChanged: (v) => _set(_filters.copyWith(showInactive: v)),
              ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Pronto'),
            ),
          ],
        ),
      ),
    );
  }
}
