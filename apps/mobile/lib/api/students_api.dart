import '../main.dart';
import 'billing_mappers.dart';
import 'students_mappers.dart';

Future<List<Map<String, dynamic>>> loadStudents() async {
  final body = await api.getJson('/students');
  return [for (final s in body['students'] as List) studentFromApi(s as Map<String, dynamic>)];
}

typedef StudentRecords = ({
  Map<String, dynamic> student,
  List<Map<String, dynamic>> enrollments,
  List<Map<String, dynamic>> attendance,
  List<Map<String, dynamic>>? invoices,
});

Future<StudentRecords> loadStudentRecords(int id, {required bool isOwner}) async {
  final (student, enrollments, lessons, invoices) = await (
    api.getJson('/students/$id'),
    api.getJson('/enrollments?studentId=$id'),
    api.getJson('/students/$id/lessons'),
    isOwner ? api.getJson('/students/$id/invoices') : Future<Map<String, dynamic>?>.value(null),
  ).wait;
  return (
    student: studentFromApi(student),
    enrollments: [for (final e in enrollments['enrollments'] as List) studentEnrollmentFromApi(e as Map<String, dynamic>)],
    attendance: [
      for (final l in lessons['lessons'] as List)
        if ((l as Map<String, dynamic>)['attendance'] != null) studentAttendanceFromApi(l),
    ],
    invoices: invoices == null
        ? null
        : [for (final i in invoices['invoices'] as List) invoiceFromApi(i as Map<String, dynamic>)],
  );
}

typedef SaveStudent = Future<int> Function(
  int? id, {
  required String name,
  required String? birthDate,
  required String? phone,
  required String? instagram,
  required String? specialNeeds,
  required bool active,
  required ({String name, String? phone, String? cpf})? guardian,
});

Future<int> saveStudent(
  int? id, {
  required String name,
  required String? birthDate,
  required String? phone,
  required String? instagram,
  required String? specialNeeds,
  required bool active,
  required ({String name, String? phone, String? cpf})? guardian,
}) async {
  final body = {
    'name': name,
    'birthDate': birthDate,
    'phone': phone,
    'instagram': instagram,
    'specialNeeds': specialNeeds,
    'active': active,
    'guardian': guardian == null ? null : {'name': guardian.name, 'phone': guardian.phone, 'cpf': guardian.cpf},
  };
  final saved = id == null ? await api.postJson('/students', body) : await api.putJson('/students/$id', body);
  return saved['id'] as int;
}

Future<void> deleteStudent(int id) async {
  await api.deleteJson('/students/$id');
}

Future<void> markLeadEnrolled(int leadId, int studentId) async {
  await api.putJson('/leads/$leadId/student', {'studentId': studentId});
}
