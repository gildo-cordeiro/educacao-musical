import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void showError(BuildContext context, Object error) {
  final message = error is PostgrestException ? error.message : error.toString();
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

String? emptyToNull(String text) => text.trim().isEmpty ? null : text.trim();
