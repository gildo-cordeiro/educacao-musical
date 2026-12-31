import 'roles.dart';

class Access {
  const Access({
    required this.isOwner,
    this.teacherId,
    this.name,
    this.permissions = const {},
  });

  factory Access.fromProfile(Map<String, dynamic> profile, String? role) =>
      Access(
        isOwner: role == ownerRole,
        teacherId: profile['teacherId'] as int?,
        name: profile['name'] as String?,
        permissions: {
          ...?(profile['permissions'] as List?)?.whereType<String>(),
        },
      );

  final bool isOwner;
  final int? teacherId;
  final String? name;
  final Set<String> permissions;

  bool can(String permission) => isOwner || permissions.contains(permission);

  int? get ownTeacherId => isOwner ? null : (teacherId ?? -1);
}
