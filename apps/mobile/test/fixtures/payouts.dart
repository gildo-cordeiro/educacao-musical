/// A payouts row with the embeds the payouts screen selects.
Map<String, dynamic> payout(
  int id,
  String student, {
  int teacherId = 1,
  String teacher = 'Ana',
  String? pixKey = 'ana@pix.com',
  num amount = 75,
  String? paidOn,
}) => {
  'id': id,
  'amount': amount,
  'status': paidOn == null ? 'pending' : 'paid',
  'paid_on': paidOn,
  'teacher': {'id': teacherId, 'name': teacher, 'pix_key': pixKey},
  'invoice': {
    'reference_month': '2027-03-01',
    'enrollment': {
      'student': {'name': student},
      'instrument': {'name': 'Violão'},
    },
  },
};
