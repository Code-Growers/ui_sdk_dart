import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class CalendarDemo extends StatefulComponent {
  const CalendarDemo({super.key, required this.today});
  final String today;
  @override
  State<CalendarDemo> createState() => _DemoState();
}

class _DemoState extends State<CalendarDemo> {
  late final calendar = CalendarController(
    today: DateTime.parse(component.today),
    mode: CalendarMode.range,
    weekStartsOn: 1,
    months: 2,
    pageBy: CalendarPageBy.page,
  );
  @override
  Component build(BuildContext context) =>
      SdkCalendar(id: 'booking-calendar', controller: calendar);
}
