import 'package:material_ui/material_ui.dart';

import '../domain/invoices.dart';
import '../formatters.dart';
import '../main.dart';
import '../utils.dart';

typedef SavePayment = Future<void> Function({
  required DateTime paidOn,
  required String method,
  required num cardFee,
});

/// Pops with true once the payment is saved.
class RecordPaymentDialog extends StatefulWidget {
  const RecordPaymentDialog({super.key, required this.invoice, this.save});
  final Map<String, dynamic> invoice;

  /// Defaults to the `record_payment` SQL function; replaced in tests.
  final SavePayment? save;

  @override
  State<RecordPaymentDialog> createState() => _RecordPaymentDialogState();
}

class _RecordPaymentDialogState extends State<RecordPaymentDialog> {
  final _form = GlobalKey<FormState>();
  final _cardFee = TextEditingController();
  DateTime _paidOn = DateUtils.dateOnly(DateTime.now());
  String _method = 'pix';
  bool _saving = false;

  num get _amount => widget.invoice['amount'] as num;

  Future<void> _saveToDb({required DateTime paidOn, required String method, required num cardFee}) =>
      supabase.rpc('record_payment', params: {
        'p_invoice': widget.invoice['id'],
        'p_paid_on': toDbDate(paidOn),
        'p_method': method,
        'p_card_fee': cardFee,
      });

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _paidOn,
      firstDate: DateTime(today.year - 1),
      lastDate: today,
    );
    if (picked != null) setState(() => _paidOn = picked);
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final save = widget.save ?? _saveToDb;
    try {
      await save(
        paidOn: _paidOn,
        method: _method,
        cardFee: _method == 'card' ? (parseDecimal(_cardFee.text) ?? 0) : 0,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showError(context, e);
    }
  }

  @override
  void dispose() {
    _cardFee.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Dar baixa'),
      content: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${studentName(widget.invoice)} · ${formatCurrency(_amount)}', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text('Pago em ${shortDateFormat.format(_paidOn)}'),
              trailing: const Icon(Icons.edit_calendar),
              onTap: _pickDate,
            ),
            const SizedBox(height: 4),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                for (final e in paymentMethodLabels.entries) ButtonSegment(value: e.key, label: Text(e.value)),
              ],
              selected: {_method},
              onSelectionChanged: (s) => setState(() => _method = s.first),
            ),
            if (_method == 'card') ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _cardFee,
                keyboardType: TextInputType.number,
                inputFormatters: moneyInputFormatters,
                decoration: const InputDecoration(
                  labelText: 'Taxa da maquininha',
                  prefixText: r'R$ ',
                  helperText: 'Deixe em branco se não houve taxa',
                ),
                validator: (v) => cardFeeError(v, _amount),
              ),
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Salvando…' : 'Confirmar'),
        ),
      ],
    );
  }
}
