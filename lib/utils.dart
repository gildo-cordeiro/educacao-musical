import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const loadErrorMessage = 'Não foi possível carregar. Verifique a internet e tente de novo.';

const _constraintMessages = {
  'enrollments_monthly_fee_positive': 'A mensalidade precisa ser maior que zero.',
  'instruments_name_unique': 'Já existe um instrumento com esse nome.',
  'rooms_name_unique': 'Já existe uma sala com esse nome.',
  'plans_name_unique': 'Já existe um plano com esse nome.',
  'plans_prices_positive': 'Os preços do plano precisam ser maiores que zero.',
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

const expiredLinkMessage =
    'O link do convite expirou ou já foi usado. Peça à escola para reenviar o convite.';

// supabase_flutter reports an invite link that comes back with an error as an error on onAuthStateChange.
bool isExpiredLinkError(Object? error) =>
    error is AuthException && (error.statusCode == 'otp_expired' || error.code == 'access_denied');

void showError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(error))));
}

String? emptyToNull(String text) => text.trim().isEmpty ? null : text.trim();

bool isValidEmail(String text) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text.trim());

// Phones are saved as typed, usually without the country code that wa.me needs.
Uri? whatsAppUri(String? phone, String message) {
  var digits = (phone ?? '').replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^0+'), '');
  if (digits.length < 10) return null;
  if (digits.length <= 11) digits = '55$digits';
  return Uri.parse('https://wa.me/$digits?text=${Uri.encodeComponent(message)}');
}
