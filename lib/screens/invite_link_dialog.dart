import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../utils.dart';

String teacherInviteMessage(String name, String link) =>
    'Olá, $name! Este é o seu convite para o app da Educação Musical. '
    'Com o app instalado no seu celular Android, toque no link abaixo para criar sua senha. '
    'Ele vale por 24 horas e só funciona uma vez, então não passe para ninguém.\n\n$link';

// The link logs the teacher in once, so it is shown only here and never saved.
class InviteLinkDialog extends StatelessWidget {
  const InviteLinkDialog({super.key, required this.name, required this.phone, required this.link});
  final String name;
  final String? phone;
  final String link;

  @override
  Widget build(BuildContext context) {
    final message = teacherInviteMessage(name, link);
    final whatsApp = whatsAppUri(phone, message);
    final messenger = ScaffoldMessenger.of(context);
    return AlertDialog(
      title: const Text('Convite pronto'),
      content: Text(
        'Envie o convite para $name${whatsApp == null ? ' (sem telefone na ficha, copie a mensagem)' : ''}. '
        'O link vale por 24 horas e funciona como uma senha temporária: mande só para o professor.',
      ),
      actions: [
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: message));
            messenger.showSnackBar(const SnackBar(content: Text('Mensagem copiada.')));
          },
          child: const Text('Copiar mensagem'),
        ),
        if (whatsApp != null)
          FilledButton.icon(
            onPressed: () async {
              if (!await launchUrl(whatsApp, mode: LaunchMode.externalApplication)) {
                messenger.showSnackBar(
                  const SnackBar(content: Text('Não foi possível abrir o WhatsApp. Copie a mensagem.')),
                );
              }
            },
            icon: const Icon(Icons.chat),
            label: const Text('Enviar pelo WhatsApp'),
          ),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Fechar')),
      ],
    );
  }
}
