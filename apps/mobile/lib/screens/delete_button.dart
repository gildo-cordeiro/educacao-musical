import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../api/api_client.dart';
import '../main.dart';
import '../utils.dart';

Future<void> Function() deleteRow(String table, Object id) =>
    () => supabase.from(table).delete().eq('id', id);

/// App bar action of an edit screen: asks to confirm, deletes and closes the screen.
/// Records with history are refused by the database (ADR 0032), with a message of its own.
class DeleteButton extends StatefulWidget {
  const DeleteButton({
    super.key,
    required this.what,
    required this.delete,
    required this.inUseMessage,
    this.result = true,
  });

  /// What is deleted, as in "Excluir [what]?", e.g. "a sala Sala 1".
  final String what;
  final Future<void> Function() delete;

  /// Shown when other records still point to this one.
  final String inUseMessage;

  /// What the screen pops with, for callers that wait for something other than `true`.
  final Object result;

  @override
  State<DeleteButton> createState() => _DeleteButtonState();
}

class _DeleteButtonState extends State<DeleteButton> {
  bool _deleting = false;

  Future<void> _confirmAndDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Excluir ${widget.what}?'),
        content: const Text('Isso não pode ser desfeito.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Excluir')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _deleting = true);
    try {
      await widget.delete();
      if (mounted) Navigator.of(context).pop(widget.result);
    } catch (e) {
      if (!mounted) return;
      setState(() => _deleting = false);
      if ((e is PostgrestException && e.code == '23503') || (e is ApiException && e.statusCode == 409)) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.inUseMessage)));
      } else {
        showError(context, e, onRetry: _confirmAndDelete);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Excluir',
      icon: const Icon(Icons.delete_outline),
      onPressed: _deleting ? null : _confirmAndDelete,
    );
  }
}
