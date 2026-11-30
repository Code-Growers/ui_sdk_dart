import 'package:timezone/data/latest_all.dart' as database;
import 'package:timezone/timezone.dart' as tz;

DateTime inCalendarZone(DateTime instant, String zone) {
  if (!tz.timeZoneDatabase.isInitialized) database.initializeTimeZones();
  return tz.TZDateTime.from(instant, tz.getLocation(zone));
}
