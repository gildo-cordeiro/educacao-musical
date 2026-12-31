import 'package:escola_musica/api/catalog_mappers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an API instrument keeps its price tier as the screens read it', () {
    expect(instrumentFromApi({'id': 1, 'name': 'Bateria', 'priceTier': 'drums'}), {
      'id': 1,
      'name': 'Bateria',
      'price_tier': 'drums',
    });
  });

  test('an API room has an id and a name', () {
    expect(roomFromApi({'id': 2, 'name': 'Sala 2'}), {'id': 2, 'name': 'Sala 2'});
  });

  test('an API plan keeps both prices and the classes per week', () {
    expect(planFromApi({'id': 3, 'name': 'Comfort', 'classesPerWeek': 2, 'drumsPrice': 140, 'standardPrice': 120}), {
      'id': 3,
      'name': 'Comfort',
      'classes_per_week': 2,
      'drums_price': 140,
      'standard_price': 120,
    });
  });
}
