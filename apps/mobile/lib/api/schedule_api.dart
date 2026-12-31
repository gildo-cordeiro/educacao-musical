import '../formatters.dart';
import '../main.dart';
import 'slots_mappers.dart';

Future<List<Map<String, dynamic>>> loadSlots() async {
  final body = await api.getJson('/slots');
  return [for (final s in body['slots'] as List) slotFromApi(s as Map<String, dynamic>)];
}

Future<int> saveSlot(
  int? id, {
  required int teacherId,
  required int roomId,
  required int weekday,
  required String startTime,
  required String kind,
  required int capacity,
  required bool active,
  int? durationMin,
}) async {
  final body = {
    'teacherId': teacherId,
    'roomId': roomId,
    'weekday': weekday,
    'startTime': startTime,
    'durationMin': ?durationMin,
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
