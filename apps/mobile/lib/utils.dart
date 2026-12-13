import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:http/http.dart' show ClientException;
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'api/api_client.dart';
import 'domain/phone.dart';

const loadErrorMessage = 'Não foi possível carregar. Verifique a internet e tente de novo.';
const noConnectionMessage = 'Sem conexão. Verifique a internet e tente de novo.';
const unknownErrorMessage = 'Algo deu errado. Tente de novo.';
const _invalidValueMessage = 'Algum valor informado não é válido.';
const _sessionExpiredMessage = 'Sua sessão expirou. Saia e entre de novo.';
const _noPermissionMessage = 'Você não tem permissão para fazer isso.';

const _constraintMessages = {
  'enrollments_monthly_fee_positive': 'A mensalidade precisa ser maior que zero.',
  'instruments_name_unique': 'Já existe um instrumento com esse nome.',
  'rooms_name_unique': 'Já existe uma sala com esse nome.',
  'plans_name_unique': 'Já existe um plano com esse nome.',
  'instruments_name_not_blank': 'Informe o nome do instrumento.',
  'rooms_name_not_blank': 'Informe o nome da sala.',
  'plans_name_not_blank': 'Informe o nome do plano.',
  'plans_prices_positive': 'Os preços do plano precisam ser maiores que zero.',
  'leads_enrolled_needs_student': 'Para marcar como matriculado, ligue o interessado a um aluno.',
  'slots_room_conflict': 'Essa sala já está ocupada nesse dia e horário.',
  'slots_teacher_conflict': 'Esse professor já tem outro horário nesse dia e hora.',
  'holidays_pkey': 'Esse dia já está marcado como feriado.',
  'invoices_card_fee_valid': 'A taxa da maquininha precisa ser menor que a mensalidade.',
  'slots_capacity_matches_kind': 'Horário individual tem 1 vaga; em grupo, pelo menos 2.',
};

// Fallbacks by SQLSTATE (and PostgREST code) for constraints without a message of their own.
const _codeMessages = {
  '23505': 'Esse cadastro já existe.',
  '23503': 'Não dá para concluir: esse cadastro está ligado a outros dados.',
  '23502': 'Preencha todos os campos obrigatórios.',
  '23514': _invalidValueMessage,
  '23P01': 'Esse horário conflita com outro já cadastrado.',
  '42501': _noPermissionMessage,
  'PGRST301': _sessionExpiredMessage,
  'PGRST303': _sessionExpiredMessage,
};

// On Android, http wraps SocketException in ClientException; on the web the browser's
// failed fetch also arrives as ClientException.
bool isNetworkError(Object error) =>
    error is ClientException || error is TimeoutException || error is AuthRetryableFetchException;

// P0001 is `raise exception` in our own SQL, whose messages are already in Portuguese.
// The invite-teacher Edge Function answers {error: <Portuguese message>}.
String friendlyError(Object error) {
  if (isNetworkError(error)) return noConnectionMessage;
  if (error is FunctionException) {
    final details = error.details;
    if (details is Map && details['error'] is String) return details['error'];
  }
  if (error is ApiException) return _apiMessage(error);
  if (error is AuthWeakPasswordException) return 'Senha fraca: use pelo menos 6 caracteres.';
  if (error is PostgrestException) {
    if (error.code == 'P0001') return error.message;
    for (final entry in _constraintMessages.entries) {
      if (error.message.contains(entry.key)) return entry.value;
    }
    final byCode = _codeMessages[error.code];
    if (byCode != null) return byCode;
    if (error.code?.startsWith('22') ?? false) return _invalidValueMessage;
  }
  if (kDebugMode) debugPrint('Unexpected error: $error');
  return unknownErrorMessage;
}

String _apiMessage(ApiException error) {
  final status = error.statusCode;
  final message = error.message;
  if (status == 401) return _sessionExpiredMessage;
  if (status == 403) return _noPermissionMessage;
  if (status >= 400 && status < 500 && message != null) return message;
  if (status == 404) return 'Não encontramos esse cadastro.';
  if (status >= 500) return 'O servidor está com problema. Tente de novo daqui a pouco.';
  return unknownErrorMessage;
}

void showError(BuildContext context, Object error, {VoidCallback? onRetry}) {
  final network = isNetworkError(error);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(friendlyError(error)),
      action: network && onRetry != null
          ? SnackBarAction(
              label: 'Tentar de novo',
              // The SnackBar outlives the screen that showed it.
              onPressed: () {
                if (context.mounted) onRetry();
              },
            )
          : null,
    ),
  );
}

class LoadError extends StatelessWidget {
  const LoadError({super.key, required this.error, required this.onRetry});

  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (kDebugMode && error != null && !isNetworkError(error!)) debugPrint('Load failed: $error');
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              error != null && isNetworkError(error!) ? noConnectionMessage : loadErrorMessage,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Tentar de novo')),
          ],
        ),
      ),
    );
  }
}

String? emptyToNull(String text) => text.trim().isEmpty ? null : text.trim();

Uri? whatsAppUri(String? phone, String message) {
  final digits = normalizePhone(phone);
  if (digits == null) return null;
  return Uri.parse('https://wa.me/$digits?text=${Uri.encodeComponent(message)}');
}
