import 'phone.dart';

class ProfileEmail {
  const ProfileEmail({required this.email, required this.confirmed, required this.viaPhone});

  factory ProfileEmail.fromJson(Map<String, dynamic> json) => ProfileEmail(
    email: json['email'] as String?,
    confirmed: json['confirmed'] as bool? ?? false,
    viaPhone: json['viaPhone'] as bool? ?? false,
  );

  final String? email;
  final bool confirmed;
  final bool viaPhone;

  bool get needsAttention => viaPhone && !confirmed;
}

final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

String? emailProblem(String? text) {
  final value = (text ?? '').trim();
  if (value.isEmpty) return 'Informe o e-mail';
  if (value.length > 254 || !_emailPattern.hasMatch(value)) {
    return 'Esse e-mail não parece certo. Confira e tente de novo.';
  }
  return null;
}

String? phoneProblem(String? text) {
  if ((text ?? '').trim().isEmpty) return 'Informe o celular';
  return normalizePhone(text) == null ? 'Informe o celular com DDD' : null;
}

String? loginProblem(String? text) {
  final value = (text ?? '').trim();
  if (value.isEmpty) return 'Informe o e-mail ou o celular';
  return loginEmail(value) == null ? 'Informe um e-mail ou um celular com DDD' : null;
}

const emailNoticeQuietDays = 30;

bool isEmailNoticeDismissed(int? dismissedAtMillis, DateTime now) {
  if (dismissedAtMillis == null) return false;
  final at = DateTime.fromMillisecondsSinceEpoch(dismissedAtMillis);
  return now.difference(at) < const Duration(days: emailNoticeQuietDays);
}

String? passwordProblem(String? password, {int minLength = 6}) =>
    (password == null || password.length < minLength) ? 'Use pelo menos $minLength caracteres' : null;

const wrongPasswordMessage = 'A senha atual não confere.';

class WrongPassword implements Exception {
  const WrongPassword();
}
