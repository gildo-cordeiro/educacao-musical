Map<String, dynamic> teacherFromApi(Map<String, dynamic> teacher) => {
  'id': teacher['id'],
  'name': teacher['name'],
  'phone': teacher['phone'],
  'pix_key': teacher['pixKey'],
  'payout_percentage': teacher['payoutPercentage'],
  'active': teacher['active'],
  'login_email': teacher['loginEmail'],
  'invite_pending': teacher['invitePending'] == true,
  'teacher_instruments': [
    for (final instrument in teacher['instruments'] as List)
      {'instrument_id': (instrument as Map<String, dynamic>)['id']},
  ],
};
