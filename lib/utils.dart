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
String friendlyError(Object error) {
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
