import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const loadErrorMessage = 'Não foi possível carregar. Verifique a internet e tente de novo.';

// P0001 is `raise exception` in our own SQL, whose messages are already in Portuguese.
String friendlyError(Object error) {
  if (error is PostgrestException && error.code == 'P0001') return error.message;
  return 'Não foi possível salvar. Verifique a internet e tente de novo.';
}

void showError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(error))));
}

String? emptyToNull(String text) => text.trim().isEmpty ? null : text.trim();
