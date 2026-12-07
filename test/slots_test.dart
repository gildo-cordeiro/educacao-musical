import 'package:escola_musica/domain/slots.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _slot({int weekday = 1, String time = '14:00:00', int capacity = 1, List links = const []}) => {
  'weekday': weekday,
  'start_time': time,
  'capacity': capacity,
  'enrollment_slots': links,
};

Map<String, dynamic> _link(int id, String status) => {
  'enrollment_id': id,
  'enrollment': {'status': status},
};

void main() {
  test('compareSlots puts Monday first, Sunday last, then orders by time', () {
    final slots = [
      _slot(weekday: 0),
      _slot(weekday: 3, time: '09:00:00'),
      _slot(weekday: 1, time: '18:00:00'),
      _slot(weekday: 1, time: '08:00:00'),
    ]..sort(compareSlots);
    expect(slots.map((s) => '${s['weekday']} ${s['start_time']}'), [
      '1 08:00:00',
      '1 18:00:00',
      '3 09:00:00',
      '0 14:00:00',
    ]);
  });

  test('ended enrollments do not take a spot', () {
    final slot = _slot(capacity: 2, links: [_link(1, 'active'), _link(2, 'ended')]);
    expect(takenSpots(slot), 1);
    expect(hasFreeSpot(slot), isTrue);
  });

  test('a full slot is still free for the enrollment already in it', () {
    final slot = _slot(links: [_link(7, 'active')]);
    expect(hasFreeSpot(slot), isFalse);
    expect(hasFreeSpot(slot, exceptEnrollmentId: 7), isTrue);
  });

  test('a slot created a moment ago has no enrollments yet', () {
    expect(hasFreeSpot({'capacity': 1}), isTrue);
  });

  test('startTimeOptions goes every half hour from 06:00 to 21:30', () {
    final times = startTimeOptions();
    expect(times.first, '06:00');
    expect(times[1], '06:30');
    expect(times.last, '21:30');
  });
}
