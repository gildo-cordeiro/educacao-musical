import 'package:escola_musica/domain/home.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('alertText joins late and due-today invoices', () {
    expect(alertText(3, 2), '3 mensalidades atrasadas e 2 vencem hoje');
    expect(alertText(1, 1), '1 mensalidade atrasada e 1 vence hoje');
    expect(alertText(0, 2), '2 vencem hoje');
    expect(alertText(0, 0), isNull);
  });

  test('hourLabel drops zero minutes and the leading zero', () {
    expect(hourLabel('09:00:00'), '9h');
    expect(hourLabel('15:30:00'), '15h30');
    expect(hourLabel('18:00'), '18h');
  });

  test('attentionBadge counts late days, says today, and hides for payouts', () {
    AttentionItem item(String kind, int daysLate) => AttentionItem.fromApi({
      'kind': kind,
      'title': 'Ana',
      'detail': 'Mensalidade',
      'daysLate': daysLate,
      'amount': 100,
    });
    expect(attentionBadge(item('overdue_invoice', 20)), (text: '20 dias', late: true));
    expect(attentionBadge(item('overdue_invoice', 1)), (text: '1 dia', late: true));
    expect(attentionBadge(item('due_invoice', 0)), (text: 'Hoje', late: false));
    expect(attentionBadge(item('payout', 0)), isNull);
  });

  test('longDate writes the weekday and month in Portuguese', () {
    expect(longDate(DateTime(2026, 12, 30)), 'Quarta-feira, 30 de dezembro.');
    expect(longDate(DateTime(2027, 1, 3)), 'Domingo, 3 de janeiro.');
  });

  test('the agenda mixes trial and regular classes, sorted by time', () {
    final summary = HomeSummary.fromApi({
      'money': null,
      'attention': [],
      'lessons': [
        {'id': 7, 'startTime': '18:00:00', 'roomName': 'Sala 2', 'teacherName': 'Rodrigo', 'students': 2},
        {'id': 8, 'startTime': '15:00:00', 'roomName': 'Sala 1', 'teacherName': 'Rodrigo', 'students': 1},
      ],
      'trials': [
        {'id': 3, 'name': 'Paulo Lima', 'time': '15:00:00', 'instrumentName': 'Violão', 'teacherName': null},
      ],
    });
    expect(summary.money, isNull);
    expect(summary.agenda.map((e) => e.title), ['Aula experimental', 'Aula, 1 aluno', 'Aula, 2 alunos']);
    expect(summary.agenda.first.detail, 'Paulo Lima · Violão');
    expect(summary.agenda.first.isTrial, isTrue);
    expect(summary.agenda.last.lessonId, 7);
  });
}
