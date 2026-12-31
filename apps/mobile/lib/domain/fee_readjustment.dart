class FeeDifference {
  const FeeDifference({
    required this.enrollmentId,
    required this.studentName,
    required this.instrumentName,
    required this.planName,
    required this.currentFee,
    required this.planFee,
  });

  factory FeeDifference.fromJson(Map<String, dynamic> json) => FeeDifference(
        enrollmentId: json['enrollmentId'] as int,
        studentName: json['studentName'] as String,
        instrumentName: json['instrumentName'] as String,
        planName: json['planName'] as String,
        currentFee: json['currentFee'] as num,
        planFee: json['planFee'] as num,
      );

  final int enrollmentId;
  final String studentName;
  final String instrumentName;
  final String planName;
  final num currentFee;
  final num planFee;
}

class FeeReadjustmentSummary {
  const FeeReadjustmentSummary({
    required this.enrollments,
    required this.openInvoices,
    required this.paidInvoicesKept,
    required this.monthlyBefore,
    required this.monthlyAfter,
  });

  factory FeeReadjustmentSummary.fromJson(Map<String, dynamic> json) => FeeReadjustmentSummary(
        enrollments: json['enrollments'] as int,
        openInvoices: json['openInvoices'] as int,
        paidInvoicesKept: json['paidInvoicesKept'] as int,
        monthlyBefore: json['monthlyBefore'] as num,
        monthlyAfter: json['monthlyAfter'] as num,
      );

  final int enrollments;
  final int openInvoices;
  final int paidInvoicesKept;
  final num monthlyBefore;
  final num monthlyAfter;
}

class FeeGroup {
  FeeGroup({required this.planName, required this.currentFee, required this.planFee});

  final String planName;
  final num currentFee;
  final num planFee;
  final List<FeeDifference> members = [];
  final List<String> instrumentNames = [];
  bool preselected = false;

  num get monthlyIncrease => (planFee - currentFee) * members.length;
}

List<FeeGroup> groupFeeDifferences(List<FeeDifference> differences) {
  final groups = <String, FeeGroup>{};
  for (final item in differences) {
    final key = '${item.planName}|${item.currentFee}|${item.planFee}';
    final group = groups.putIfAbsent(
      key,
      () => FeeGroup(planName: item.planName, currentFee: item.currentFee, planFee: item.planFee),
    );
    group.members.add(item);
    if (!group.instrumentNames.contains(item.instrumentName)) group.instrumentNames.add(item.instrumentName);
  }
  final result = groups.values.toList();
  final largestOfPlan = <String, FeeGroup>{};
  for (final group in result) {
    final key = '${group.planName}|${group.planFee}';
    final largest = largestOfPlan[key];
    if (largest == null || group.members.length > largest.members.length) largestOfPlan[key] = group;
  }
  for (final group in result) {
    group.preselected = identical(largestOfPlan['${group.planName}|${group.planFee}'], group);
  }
  return result;
}

const _monthNames = [
  'Janeiro',
  'Fevereiro',
  'Março',
  'Abril',
  'Maio',
  'Junho',
  'Julho',
  'Agosto',
  'Setembro',
  'Outubro',
  'Novembro',
  'Dezembro',
];

String readjustmentMonthValue(DateTime month) => '${month.year}-${month.month.toString().padLeft(2, '0')}';

String readjustmentMonthLabel(DateTime month) => '${_monthNames[month.month - 1]} de ${month.year}';

List<DateTime> readjustmentMonths(DateTime now) => [DateTime(now.year, now.month), DateTime(now.year, now.month + 1)];
