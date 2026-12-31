Map<String, dynamic> instrumentFromApi(Map<String, dynamic> instrument) =>
    {'id': instrument['id'], 'name': instrument['name'], 'price_tier': instrument['priceTier']};

Map<String, dynamic> roomFromApi(Map<String, dynamic> room) => {'id': room['id'], 'name': room['name']};

Map<String, dynamic> planFromApi(Map<String, dynamic> plan) => {
  'id': plan['id'],
  'name': plan['name'],
  'classes_per_week': plan['classesPerWeek'],
  'drums_price': plan['drumsPrice'],
  'standard_price': plan['standardPrice'],
};
