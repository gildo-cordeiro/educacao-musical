import '../domain/fee_readjustment.dart';
import '../main.dart';

Future<List<FeeDifference>> loadFeeDifferences() async {
  final body = await api.getJson('/enrollments/fee-differences');
  return [for (final d in body['differences'] as List) FeeDifference.fromJson(d as Map<String, dynamic>)];
}

Future<FeeReadjustmentSummary> previewFeeReadjustment(String month, List<int> enrollmentIds) async {
  final body = await api.postJson(
    '/enrollments/fee-readjustment/preview',
    {'fromMonth': month, 'enrollmentIds': enrollmentIds},
  );
  return FeeReadjustmentSummary.fromJson(body);
}

Future<FeeReadjustmentSummary> applyFeeReadjustment(String month, List<int> enrollmentIds) async {
  final body = await api.postJson(
    '/enrollments/fee-readjustment',
    {'fromMonth': month, 'enrollmentIds': enrollmentIds},
  );
  return FeeReadjustmentSummary.fromJson(body);
}
