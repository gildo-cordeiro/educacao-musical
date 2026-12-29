/// A row of invoices_with_status with the embeds the monthly fees screen selects.
Map<String, dynamic> invoice(
  String student,
  String status, {
  String due = '2027-03-10',
  num amount = 150,
  String? phone = '84 99999-0000',
  Map<String, dynamic>? guardian,
  String? paidOn,
  String? paymentMethod,
  num cardFee = 0,
  num? schoolNet,
}) => {
  'id': student.hashCode,
  'reference_month': '2027-03-01',
  'due_date': due,
  'amount': amount,
  'computed_status': status,
  'paid_on': paidOn ?? (status == 'paid' ? '2027-03-05' : null),
  'payment_method': paymentMethod ?? (status == 'paid' ? 'pix' : null),
  'card_fee': cardFee,
  'school_net': schoolNet,
  'enrollment': {
    'instrument': {'name': 'Violão'},
    'student': {'name': student, 'phone': phone, 'guardian': guardian},
  },
};
