/// Age in whole years on [today] (defaults to now).
int ageFrom(DateTime birthDate, {DateTime? today}) {
  final now = today ?? DateTime.now();
  var years = now.year - birthDate.year;
  if (now.month < birthDate.month || (now.month == birthDate.month && now.day < birthDate.day)) {
    years--;
  }
  return years;
}
