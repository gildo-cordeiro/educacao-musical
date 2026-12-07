import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'domain/phone.dart';

const loadErrorMessage = 'Não foi possível carregar. Verifique a internet e tente de novo.';

const _constraintMessages = {
  'enrollments_monthly_fee_positive': 'A mensalidade precisa ser maior que zero.',
  'instruments_name_unique': 'Já existe um instrumento com esse nome.',
  'rooms_name_unique': 'Já existe uma sala com esse nome.',
  'plans_name_unique': 'Já existe um plano com esse nome.',
  'plans_prices_positive': 'Os preços do plano precisam ser maiores que zero.',
  'slots_room_conflict': 'Essa sala já está ocupada nesse dia e horário.',
  'slots_teacher_conflict': 'Esse professor já tem outro horário nesse dia e hora.',
  'holidays_pkey': 'Esse dia já está marcado como feriado.',
  'invoices_card_fee_valid': 'A taxa da maquininha precisa ser menor que a mensalidade.',
  'slots_capacity_matches_kind': 'Horário individual tem 1 vaga; em grupo, pelo menos 2.',
};

// P0001 is `raise exception` in our own SQL, whose messages are already in Portuguese.
// The invite-teacher Edge Function answers {error: <Portuguese message>}.
String friendlyError(Object error) {
  if (error is FunctionException) {
    final details = error.details;
    if (details is Map && details['error'] is String) return details['error'];
  }
  if (error is AuthWeakPasswordException) return 'Senha fraca: use pelo menos 6 caracteres.';
  if (error is PostgrestException) {
    if (error.code == 'P0001') return error.message;
    for (final entry in _constraintMessages.entries) {
      if (error.message.contains(entry.key)) return entry.value;
    }
  }
  return 'Não foi possível salvar. Verifique a internet e tente de novo.';
}

void showError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(error))));
}

String? emptyToNull(String text) => text.trim().isEmpty ? null : text.trim();

Uri? whatsAppUri(String? phone, String message) {
  final digits = normalizePhone(phone);
  if (digits == null) return null;
  return Uri.parse('https://wa.me/$digits?text=${Uri.encodeComponent(message)}');
}
