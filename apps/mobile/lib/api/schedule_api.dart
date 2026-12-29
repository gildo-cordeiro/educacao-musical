import '../formatters.dart';
import '../main.dart';

Future<int> saveSlot(
  int? id, {
  required int teacherId,
  required int roomId,
  required int weekday,
  required String startTime,
  required String kind,
  required int capacity,
  required bool active,
}) async {
  final body = {
    'teacherId': teacherId,
    'roomId': roomId,
    'weekday': weekday,
    'startTime': startTime,
    'kind': kind,
    'capacity': capacity,
    'active': active,
  };
  final saved = id == null ? await api.postJson('/slots', body) : await api.putJson('/slots/$id', body);
  return saved['id'] as int;
}

Future<void> deleteSlot(int id) async {
  await api.deleteJson('/slots/$id');
}

Future<int> saveEnrollment(
  int? id, {
  required int studentId,
  required int instrumentId,
  required int teacherId,
  required int planId,
  required num monthlyFee,
  required DateTime startDate,
  required int dueDay,
  required bool active,
  required List<int> slotIds,
}) async {
  final body = {
    'studentId': studentId,
    'instrumentId': instrumentId,
    'teacherId': teacherId,
    'planId': planId,
    'monthlyFee': monthlyFee,
    'startDate': toDbDate(startDate),
    'dueDay': dueDay,
    'status': active ? 'active' : 'ended',
    'slotIds': slotIds,
  };
  final saved = id == null ? await api.postJson('/enrollments', body) : await api.putJson('/enrollments/$id', body);
  return saved['id'] as int;
}

Future<void> generateLessons(String date) async {
  await api.postJson('/lessons/generate?date=$date');
}
