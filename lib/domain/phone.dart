// Brazilian phones are saved as typed, usually without the country code. Returns digits with it, or null.
String? normalizePhone(String? phone) {
  var digits = (phone ?? '').replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^0+'), '');
  if (digits.length < 10) return null;
  if (digits.length <= 11) digits = '55$digits';
  return digits;
}

const _teacherLoginDomain = 'tel.invalid';

// Teachers log in with their phone. Supabase Auth needs an e-mail (or a paid SMS provider) for a login,
// so the phone becomes an address that is never mailed: .invalid is a reserved top-level domain.
String? teacherLoginEmail(String? phone) {
  final digits = normalizePhone(phone);
  return digits == null ? null : '$digits@$_teacherLoginDomain';
}

bool isTeacherLoginEmail(String? email) => email?.endsWith('@$_teacherLoginDomain') ?? false;

// The login screen takes the owner's e-mail or a teacher's phone.
String? loginEmail(String input) =>
    input.contains('@') ? input.trim().toLowerCase() : teacherLoginEmail(input);
