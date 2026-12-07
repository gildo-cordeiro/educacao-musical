import 'package:material_ui/material_ui.dart';

import '../formatters.dart';
import '../main.dart';
import '../utils.dart';

Future<void> _saveHoliday(DateTime date, String? name) =>
    supabase.from('holidays').insert({'date': toDbDate(date), 'name': name});

/// Marks [date] as a holiday; pops with true once saved.
class HolidayDialog extends StatefulWidget {
  const HolidayDialog({super.key, required this.date, this.save = _saveHoliday});
  final DateTime date;
  final Future<void> Function(DateTime date, String? name) save;

  @override
  State<HolidayDialog> createState() => _HolidayDialogState();
}

class _HolidayDialogState extends State<HolidayDialog> {
  final _name = TextEditingController();
  bool _saving = false;

  Future<void> _submit() async {
    setState(() => _saving = true);
    try {
      await widget.save(widget.date, emptyToNull(_name.text));
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showError(context, e);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Marcar feriado'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${weekdayOf(widget.date)}, ${formatLongDate(widget.date)}. '
            'As aulas do dia contam como dadas e a mensalidade não muda.'),
        const SizedBox(height: 12),
        TextField(
          controller: _name,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          maxLength: 60,
          decoration: const InputDecoration(labelText: 'Nome do feriado (opcional)'),
          onSubmitted: (_) => _submit(),
        ),
      ]),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: const Text('Marcar feriado'),
        ),
      ],
    );
  }
}
