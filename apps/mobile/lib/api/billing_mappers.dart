Map<String, dynamic> invoiceFromApi(Map<String, dynamic> json) {
  final guardianName = json['guardianName'] as String?;
  return {
    'id': json['id'],
    'reference_month': json['referenceMonth'],
    'due_date': json['dueDate'],
    'amount': json['amount'],
    'computed_status': json['status'],
    'paid_on': json['paidOn'],
    'payment_method': json['paymentMethod'],
    'card_fee': json['cardFee'],
    'school_net': json['schoolNet'],
    'enrollment': {
      'instrument': {'name': json['instrumentName']},
      'student': {
        'name': json['studentName'],
        'phone': json['studentPhone'],
        'guardian': guardianName == null ? null : {'name': guardianName, 'phone': json['guardianPhone']},
      },
    },
  };
}

Map<String, dynamic> payoutFromApi(Map<String, dynamic> json) => {
      'id': json['id'],
      'amount': json['amount'],
      'status': json['status'],
      'paid_on': json['paidOn'],
      'teacher': {'id': json['teacherId'], 'name': json['teacherName'], 'pix_key': json['teacherPixKey']},
      'invoice': {
        'reference_month': json['referenceMonth'],
        'enrollment': {
          'student': {'name': json['studentName']},
          'instrument': {'name': json['instrumentName']},
        },
      },
    };
