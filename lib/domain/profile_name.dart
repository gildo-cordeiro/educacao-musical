/// The name to greet the user by, or null when the profile only has the placeholder
/// the database derives from the login e-mail.
String? greetingName(String? profileName, String? email) {
  final name = profileName?.trim() ?? '';
  if (name.isEmpty) return null;
  final emailPrefix = email?.split('@').first.toLowerCase();
  return name.toLowerCase() == emailPrefix ? null : name;
}
