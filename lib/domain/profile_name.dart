/// The name to greet the user by, or null when the profile only has the placeholder
/// the database derives from the login e-mail.
String? greetingName(String? profileName, String? email) {
  final name = profileName?.trim() ?? '';
  if (name.isEmpty) return null;
  return name == email?.split('@').first ? null : name;
}
