import 'catalog_api.dart';
import 'lessons_api.dart';
import 'schedule_api.dart';

typedef CalendarData = ({
  List<Map<String, dynamic>> lessons,
  List<Map<String, dynamic>> holidays,
  List<Map<String, dynamic>> slots,
  List<Map<String, dynamic>> rooms,
});

/// Everything the calendar draws for the days from [from] to [to]: lessons, holidays, weekly slots and rooms.
Future<CalendarData> loadCalendarData(DateTime from, DateTime to) async {
  final [period, slots, rooms] = await Future.wait<Object>([loadLessonPeriod(from, to), loadSlots(), loadRooms()]);
  final lessons = period as LessonPeriod;
  return (
    lessons: lessons.lessons,
    holidays: lessons.holidays,
    slots: slots as List<Map<String, dynamic>>,
    rooms: rooms as List<Map<String, dynamic>>,
  );
}
