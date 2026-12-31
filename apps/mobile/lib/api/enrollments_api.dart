import '../main.dart';
import 'enrollments_mappers.dart';

Future<List<Map<String, dynamic>>> loadEnrollments() async {
  final body = await api.getJson('/enrollments');
  return [
    for (final e in body['enrollments'] as List) enrollmentFromApi(e as Map<String, dynamic>),
  ]..sort((a, b) => (b['id'] as int).compareTo(a['id'] as int));
}

Future<void> deleteEnrollment(int id) async {
  await api.deleteJson('/enrollments/$id');
}
