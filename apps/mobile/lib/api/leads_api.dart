import '../main.dart';
import 'leads_mappers.dart';

Future<List<Map<String, dynamic>>> loadLeads() async {
  final body = await api.getJson('/leads');
  return [for (final l in body['leads'] as List) leadFromApi(l as Map<String, dynamic>)];
}

Future<void> saveLead(
  int? id, {
  required String name,
  required String? phone,
  required int? instrumentId,
  required int? teacherId,
  required DateTime trialAt,
  required String? status,
}) async {
  final body = {
    'name': name,
    'phone': phone,
    'instrumentId': instrumentId,
    'teacherId': teacherId,
    'trialClassAt': trialAt.toUtc().toIso8601String(),
    'status': status,
  };
  if (id == null) {
    await api.postJson('/leads', body);
  } else {
    await api.putJson('/leads/$id', body);
  }
}

Future<void> setLeadStatus(int id, String status) async {
  await api.putJson('/leads/$id/status', {'status': status});
}

Future<void> deleteLead(int id) async {
  await api.deleteJson('/leads/$id');
}
