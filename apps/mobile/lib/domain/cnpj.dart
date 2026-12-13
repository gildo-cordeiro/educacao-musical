bool isValidCnpj(String text) {
  final d = text.replaceAll(RegExp(r'\D'), '');
  if (d.length != 14 || RegExp('^${d[0]}+\$').hasMatch(d)) return false;
  final n = d.split('').map(int.parse).toList();
  int check(List<int> weights) {
    var sum = 0;
    for (var i = 0; i < weights.length; i++) {
      sum += n[i] * weights[i];
    }
    final rest = sum % 11;
    return rest < 2 ? 0 : 11 - rest;
  }

  return check([5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2]) == n[12] && check([6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2]) == n[13];
}
