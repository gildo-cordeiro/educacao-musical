import '../main.dart';
import 'teachers_mappers.dart';

Future<List<Map<String, dynamic>>> loadTeachers() async {
  final body = await api.getJson('/teachers');
  return [for (final t in body['teachers'] as List) teacherFromApi(t as Map<String, dynamic>)];
}

Future<int> saveTeacher(
  int? id, {
  required String name,
  required String? phone,
  required String? pixKey,
  required num payoutPercentage,
  required bool active,
  required List<int> instrumentIds,
}) async {
  final body = {
    'name': name,
    'phone': phone,
    'pixKey': pixKey,
    'payoutPercentage': payoutPercentage,
    'active': active,
    'instrumentIds': instrumentIds,
  };
  final saved = id == null ? await api.postJson('/teachers', body) : await api.putJson('/teachers/$id', body);
  return saved['id'] as int;
}

Future<void> deleteTeacher(int id) async {
  await api.deleteJson('/teachers/$id');
}
