import 'package:material_ui/material_ui.dart';

import '../formatters.dart';
import '../utils.dart';

/// Pops with true once saved.
class MarkPayoutsPaidDialog extends StatefulWidget {
  const MarkPayoutsPaidDialog({
    super.key,
    required this.teacherName,
    required this.amount,
    required this.count,
    required this.save,
  });
  final String teacherName;
  final num amount;
  final int count;
  final Future<void> Function(DateTime paidOn) save;

  @override
  State<MarkPayoutsPaidDialog> createState() => _MarkPayoutsPaidDialogState();
}

class _MarkPayoutsPaidDialogState extends State<MarkPayoutsPaidDialog> {
  DateTime _paidOn = DateUtils.dateOnly(DateTime.now());
  bool _saving = false;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _paidOn,
      firstDate: DateTime(now.year - 1),
      lastDate: now,
    );
    if (picked != null && mounted) setState(() => _paidOn = picked);
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    try {
      await widget.save(_paidOn);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final what = widget.count == 1 ? '1 aluno' : '${widget.count} alunos';
    return AlertDialog(
      title: const Text('Registrar repasse'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${formatCurrency(widget.amount)} para ${widget.teacherName} ($what).'),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _saving ? null : _pickDate,
          icon: const Icon(Icons.event),
          label: Text('Pago em ${shortDateFormat.format(_paidOn)}'),
        ),
      ]),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: const Text('Marcar como pago'),
        ),
      ],
    );
  }
}
