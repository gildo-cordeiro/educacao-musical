import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../utils.dart';

String teacherInviteMessage(String name, String code) =>
    'Olá, $name! Você foi convidado para o app da Educação Musical.\n'
    '1. Instale o app no seu celular Android.\n'
    '2. Abra o app e toque em "Recebi um convite".\n'
    '3. Digite este celular e o código: $code\n'
    'Depois é só criar sua senha. O código vale por 24 horas e só funciona uma vez, então não passe para ninguém.';

String passwordResetMessage(String name, String code) =>
    'Olá, $name! Este é o código para criar uma nova senha no app da Educação Musical.\n'
    '1. Abra o app e toque em "Recebi um convite".\n'
    '2. Digite o seu celular e o código: $code\n'
    'Depois crie a nova senha. O código vale por 24 horas e só funciona uma vez, então não passe para ninguém.';

// The code logs the teacher in once, so it is shown only here and never saved.
class InviteCodeDialog extends StatelessWidget {
  const InviteCodeDialog({
    super.key,
    required this.name,
    required this.phone,
    required this.code,
    this.reset = false,
  });
  final String name;
  final String? phone;
  final String code;
  final bool reset;

  @override
  Widget build(BuildContext context) {
    final message = reset ? passwordResetMessage(name, code) : teacherInviteMessage(name, code);
    final whatsApp = whatsAppUri(phone, message);
    final messenger = ScaffoldMessenger.of(context);
    return AlertDialog(
      title: Text(reset ? 'Código para nova senha' : 'Convite pronto'),
      content: Text(
        'Envie ${reset ? 'o código' : 'o convite'} para $name${whatsApp == null ? ' (sem telefone na ficha, copie a mensagem)' : ''}. '
        'O código vale por 24 horas e funciona como uma senha temporária: mande só para o professor.',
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
