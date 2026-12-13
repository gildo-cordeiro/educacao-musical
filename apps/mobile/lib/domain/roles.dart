const ownerRole = 'owner';
const teacherRole = 'teacher';

String? chooseRole(List<String> roles, String? preferred) {
  if (preferred != null && roles.contains(preferred)) return preferred;
  return roles.length == 1 ? roles.single : null;
}

String roleLabel(String role) => switch (role) {
      ownerRole => 'Administrador',
      teacherRole => 'Professor',
      _ => role,
    };

List<String> rolesOf(Map<String, dynamic> profile) {
  final roles = profile['roles'];
  if (roles is List) return roles.whereType<String>().toList();
  final role = profile['role'];
  return role is String ? [role] : const [];
}
