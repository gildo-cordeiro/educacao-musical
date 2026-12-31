import '../domain/home.dart';
import '../main.dart';

Future<HomeSummary> loadHomeSummary() async => HomeSummary.fromApi(await api.getJson('/home'));
