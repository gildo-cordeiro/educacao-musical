class MoneyTotal {
  const MoneyTotal({required this.count, required this.total});
  factory MoneyTotal.fromApi(Map<String, dynamic> json) =>
      MoneyTotal(count: json['count'] as int, total: json['total'] as num);

  final int count;
  final num total;
}

class MoneySummary {
  const MoneySummary({required this.overdue, required this.dueToday, required this.payoutsToPay});
  factory MoneySummary.fromApi(Map<String, dynamic> json) => MoneySummary(
    overdue: MoneyTotal.fromApi(json['overdue'] as Map<String, dynamic>),
    dueToday: MoneyTotal.fromApi(json['dueToday'] as Map<String, dynamic>),
    payoutsToPay: MoneyTotal.fromApi(json['payoutsToPay'] as Map<String, dynamic>),
  );

  final MoneyTotal overdue;
  final MoneyTotal dueToday;
  final MoneyTotal payoutsToPay;
}

enum AttentionKind { overdueInvoice, dueInvoice, payout }

class AttentionItem {
  const AttentionItem({
    required this.kind,
    required this.title,
    required this.detail,
    required this.daysLate,
    required this.amount,
  });
  factory AttentionItem.fromApi(Map<String, dynamic> json) => AttentionItem(
    kind: switch (json['kind']) {
      'overdue_invoice' => AttentionKind.overdueInvoice,
      'due_invoice' => AttentionKind.dueInvoice,
      _ => AttentionKind.payout,
    },
    title: json['title'] as String,
    detail: json['detail'] as String,
    daysLate: json['daysLate'] as int,
    amount: json['amount'] as num,
  );

  final AttentionKind kind;
  final String title;
  final String detail;
  final int daysLate;
  final num amount;
}

class TodayLesson {
  const TodayLesson({
    required this.id,
    required this.startTime,
    required this.roomName,
    required this.teacherName,
    required this.students,
  });
  factory TodayLesson.fromApi(Map<String, dynamic> json) => TodayLesson(
    id: json['id'] as int,
    startTime: json['startTime'] as String,
    roomName: json['roomName'] as String,
    teacherName: json['teacherName'] as String,
    students: json['students'] as int,
  );

  final int id;
  final String startTime;
  final String roomName;
  final String teacherName;
  final int students;
}

class TodayTrial {
  const TodayTrial({
    required this.id,
    required this.name,
    required this.time,
    required this.instrumentName,
    required this.teacherName,
  });
  factory TodayTrial.fromApi(Map<String, dynamic> json) => TodayTrial(
    id: json['id'] as int,
    name: json['name'] as String,
    time: json['time'] as String,
    instrumentName: json['instrumentName'] as String?,
    teacherName: json['teacherName'] as String?,
  );

  final int id;
  final String name;
  final String time;
  final String? instrumentName;
  final String? teacherName;
}

class HomeSummary {
  const HomeSummary({required this.money, required this.attention, required this.lessons, required this.trials});
  factory HomeSummary.fromApi(Map<String, dynamic> json) => HomeSummary(
    money: json['money'] == null ? null : MoneySummary.fromApi(json['money'] as Map<String, dynamic>),
    attention: [for (final a in json['attention'] as List) AttentionItem.fromApi(a as Map<String, dynamic>)],
    lessons: [for (final l in json['lessons'] as List) TodayLesson.fromApi(l as Map<String, dynamic>)],
    trials: [for (final t in json['trials'] as List) TodayTrial.fromApi(t as Map<String, dynamic>)],
  );

  final MoneySummary? money;
  final List<AttentionItem> attention;
  final List<TodayLesson> lessons;
  final List<TodayTrial> trials;

  List<AgendaEntry> get agenda => [
    for (final t in trials)
      AgendaEntry(
        time: t.time,
        title: 'Aula experimental',
        detail: [t.name, t.instrumentName, t.teacherName].whereType<String>().join(' · '),
        trialId: t.id,
      ),
    for (final l in lessons)
      AgendaEntry(
        time: l.startTime,
        title: 'Aula, ${plural(l.students, 'aluno', 'alunos')}',
        detail: l.roomName,
        teacherName: l.teacherName,
        lessonId: l.id,
      ),
  ]..sort((a, b) => a.time.compareTo(b.time));
}

class AgendaEntry {
  const AgendaEntry({
    required this.time,
    required this.title,
    required this.detail,
    this.teacherName,
    this.trialId,
    this.lessonId,
  });

  final String time;
  final String title;
  final String detail;
  final String? teacherName;
  final int? trialId;
  final int? lessonId;

  bool get isTrial => trialId != null;
}

String plural(int count, String one, String many) => '$count ${count == 1 ? one : many}';

String? alertText(int overdue, int dueToday) {
  final parts = [
    if (overdue > 0) plural(overdue, 'mensalidade atrasada', 'mensalidades atrasadas'),
    if (dueToday > 0) '$dueToday ${dueToday == 1 ? 'vence' : 'vencem'} hoje',
  ];
  return parts.isEmpty ? null : parts.join(' e ');
}

String hourLabel(String time) {
  final parts = time.split(':');
  final hour = int.parse(parts[0]);
  final minute = parts.length > 1 ? parts[1] : '00';
  return minute == '00' ? '${hour}h' : '${hour}h$minute';
}

({String text, bool late})? attentionBadge(AttentionItem item) => switch (item.kind) {
  AttentionKind.overdueInvoice => (text: plural(item.daysLate, 'dia', 'dias'), late: true),
  AttentionKind.dueInvoice => (text: 'Hoje', late: false),
  AttentionKind.payout => null,
};

const _longWeekdays = [
  'Segunda-feira',
  'Terça-feira',
  'Quarta-feira',
  'Quinta-feira',
  'Sexta-feira',
  'Sábado',
  'Domingo',
];

const _longMonths = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];

String longDate(DateTime day) => '${_longWeekdays[day.weekday - 1]}, ${day.day} de ${_longMonths[day.month - 1]}.';
