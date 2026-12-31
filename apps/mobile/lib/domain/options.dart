List<Map<String, dynamic>> activeOrCurrent(List<Map<String, dynamic>> rows, {Iterable<Object?> currentIds = const []}) => [
  for (final row in rows)
    if (row['active'] == true || currentIds.contains(row['id'])) row,
];
