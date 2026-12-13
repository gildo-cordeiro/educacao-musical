import 'package:escola_musica/domain/invoices.dart';
import 'package:escola_musica/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/invoices.dart';

void main() {
  test('monthTotals: expected is everything, received only paid', () {
    final totals = monthTotals([
      invoice('Ana', 'paid', amount: 150),
      invoice('Bia', 'overdue', amount: 200.5),
      invoice('Caio', 'open', amount: 100),
    ]);
    expect(totals.expected, 450.5);
    expect(totals.received, 150);
    expect(totals.pending, 300.5);
  });

  test('monthTotals: schoolNet adds only what paid invoices leave for the school', () {
    final totals = monthTotals([
      invoice('Ana', 'paid', amount: 200, schoolNet: 96.5),
      invoice('Bia', 'paid', amount: 100, schoolNet: 50),
      invoice('Caio', 'open', amount: 100),
    ]);
    expect(totals.schoolNet, 146.5);
  });

  test('filterInvoices by status and accent-insensitive name, unpaid first by due date', () {
    final list = [
      invoice('João', 'paid', due: '2027-03-01'),
      invoice('Bia', 'open', due: '2027-03-20'),
      invoice('Ana', 'overdue', due: '2027-03-05'),
      invoice('Caio', 'due_soon', due: '2027-03-05'),
    ];
    expect(filterInvoices(list).map(studentName), ['Ana', 'Caio', 'Bia', 'João']);
    expect(filterInvoices(list, status: 'overdue').map(studentName), ['Ana']);
    expect(filterInvoices(list, search: ' joao ').map(studentName), ['João']);
    expect(filterInvoices(list, search: 'JOÃO').map(studentName), ['João']);
  });

  test('canRemind only overdue and due soon', () {
    expect(['overdue', 'due_soon', 'open', 'paid'].map((s) => canRemind(invoice('A', s))),
        [true, true, false, false]);
  });

  test('reminder goes to the student, or to the guardian when the student has no phone', () {
    final guardian = {'name': 'Rita', 'phone': '84 98888-0000'};
    expect(reminderContact(invoice('Ana', 'overdue', guardian: guardian)),
        (phone: '84 99999-0000', name: 'Ana'));
    expect(reminderContact(invoice('Ana', 'overdue', phone: null, guardian: guardian)),
        (phone: '84 98888-0000', name: 'Rita'));
    expect(reminderContact(invoice('Ana', 'overdue', phone: ' ')), (phone: ' ', name: 'Ana'));
  });

  test('reminderMessage for a due-soon invoice', () {
    expect(
      reminderMessage(invoice('Ana', 'due_soon')),
      'Olá, Ana! Aqui é da escola de música. Passando para lembrar que sua mensalidade de Violão '
      'referente a março, no valor de R\$ 150,00, vence em 10/03/2027.',
    );
  });

  test('reminderMessage to a guardian about an overdue invoice', () {
    final message = reminderMessage(
        invoice('Ana', 'overdue', phone: null, guardian: {'name': 'Rita', 'phone': '84 98888-0000'}));
    expect(message, startsWith('Olá, Rita!'));
    expect(message, contains('a mensalidade de Ana de Violão'));
    expect(message, contains('venceu em 10/03/2027 e ainda está em aberto'));
  });

  test('paymentSummary shows date, method and the card fee only when there is one', () {
    expect(paymentSummary(invoice('Ana', 'paid')), 'Paga em 05/03/2027 · Pix');
    expect(paymentSummary(invoice('Ana', 'paid', paymentMethod: 'card', cardFee: 3.5)),
        'Paga em 05/03/2027 · Cartão (taxa ${formatCurrency(3.5)})');
  });

  test('paymentSummary shows what is left for the school when the API sends it', () {
    expect(paymentSummary(invoice('Ana', 'paid', schoolNet: 75)),
        'Paga em 05/03/2027 · Pix · Escola fica com ${formatCurrency(75)}');
  });

  test('cardFeeError accepts empty or a fee below the amount', () {
    expect(cardFeeError('', 150), isNull);
    expect(cardFeeError('4,99', 150), isNull);
    expect(cardFeeError('abc', 150), 'Informe um valor válido');
    expect(cardFeeError('-1', 150), 'Informe um valor válido');
    expect(cardFeeError('4,999', 150), 'Informe um valor válido');
    expect(cardFeeError('150', 150), 'A taxa precisa ser menor que a mensalidade');
  });
}
