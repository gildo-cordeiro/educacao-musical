import '../main.dart';

Future<void> saveMyName(String name) async {
  await api.putJson('/profile/name', {'name': name});
}
