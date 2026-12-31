import '../main.dart';
import 'catalog_mappers.dart';

Future<List<Map<String, dynamic>>> loadInstruments() async {
  final body = await api.getJson('/instruments');
  return [for (final i in body['instruments'] as List) instrumentFromApi(i as Map<String, dynamic>)];
}

Future<List<Map<String, dynamic>>> loadRooms() async {
  final body = await api.getJson('/rooms');
  return [for (final r in body['rooms'] as List) roomFromApi(r as Map<String, dynamic>)];
}

Future<List<Map<String, dynamic>>> loadPlans() async {
  final body = await api.getJson('/plans');
  return [for (final p in body['plans'] as List) planFromApi(p as Map<String, dynamic>)];
}

Future<void> saveInstrument(int? id, {required String name, required String priceTier}) async {
  final body = {'name': name, 'priceTier': priceTier};
  if (id == null) {
    await api.postJson('/instruments', body);
  } else {
    await api.putJson('/instruments/$id', body);
  }
}

Future<void> deleteInstrument(int id) async {
  await api.deleteJson('/instruments/$id');
}

Future<void> saveRoom(int? id, {required String name}) async {
  final body = {'name': name};
  if (id == null) {
    await api.postJson('/rooms', body);
  } else {
    await api.putJson('/rooms/$id', body);
  }
}

Future<void> deleteRoom(int id) async {
  await api.deleteJson('/rooms/$id');
}

Future<void> savePlan(
  int? id, {
  required String name,
  required int classesPerWeek,
  required num drumsPrice,
  required num standardPrice,
}) async {
  final body = {
    'name': name,
    'classesPerWeek': classesPerWeek,
    'drumsPrice': drumsPrice,
    'standardPrice': standardPrice,
  };
  if (id == null) {
    await api.postJson('/plans', body);
  } else {
    await api.putJson('/plans/$id', body);
  }
}

Future<void> deletePlan(int id) async {
  await api.deleteJson('/plans/$id');
}
