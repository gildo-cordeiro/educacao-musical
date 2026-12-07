import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../domain/push_prompt.dart';
import '../utils.dart';

/// On the owner's home: turns on the daily money summary on this phone (issue #32, ADR 0030).
class NotificationsCard extends StatefulWidget {
  const NotificationsCard({super.key, required this.load, required this.enable});
  final Future<PushPrompt> Function() load;

  /// Returns false when the user said no to the browser's question.
  final Future<bool> Function() enable;

  @override
  State<NotificationsCard> createState() => _NotificationsCardState();
}

class _NotificationsCardState extends State<NotificationsCard> {
  PushPrompt _prompt = PushPrompt.hidden;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    widget.load().then((p) {
      if (mounted) setState(() => _prompt = p);
    }, onError: (Object e) => debugPrint('notifications card: $e'));
  }

  Future<void> _enable() async {
    setState(() => _busy = true);
    try {
      final allowed = await widget.enable();
      if (!mounted) return;
      setState(() => _prompt = allowed ? PushPrompt.hidden : PushPrompt.blocked);
      if (allowed) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pronto! O resumo chega todo dia às 8h, quando houver algo a pagar ou receber.')),
        );
      }
    } on TimeoutException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Este navegador não deixou ativar os avisos. Feche o app, abra de novo e tente outra vez.')));
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (String title, String subtitle) = switch (_prompt) {
      PushPrompt.hidden => ('', ''),
      PushPrompt.enable => (
          'Avisos de mensalidades e repasses',
          'Receba neste celular um resumo diário do que vence, do que está atrasado e dos repasses.',
        ),
      PushPrompt.addToHomeScreen => (
          'Quer receber avisos?',
          'Toque em Compartilhar > Adicionar à Tela de Início e abra o app pelo ícone (iOS 16.4 ou mais novo).',
        ),
      PushPrompt.blocked => (
          'Avisos bloqueados',
          'Para receber o resumo diário, ative em Ajustes > Notificações > Educação Musical.',
        ),
    };
    if (_prompt == PushPrompt.hidden) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ListTile(
              leading: Icon(
                _prompt == PushPrompt.blocked ? Icons.notifications_off : Icons.notifications_active,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: Text(title),
              subtitle: Text(subtitle),
            ),
            if (_prompt == PushPrompt.enable)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: FilledButton(
                  onPressed: _busy ? null : _enable,
                  child: Text(_busy ? 'Ativando…' : 'Ativar avisos'),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
