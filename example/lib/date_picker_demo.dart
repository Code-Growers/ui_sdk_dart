import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class DatePickerDemo extends StatefulComponent {
  const DatePickerDemo({super.key, required this.today});
  final String today;
  @override
  State<DatePickerDemo> createState() => _DemoState();
}

class _DemoState extends State<DatePickerDemo> {
  late final picker = DatePickerController(
    today: DateTime.parse(component.today),
  );
  @override
  Component build(BuildContext context) => SdkDatePicker(
    id: 'release-date',
    label: 'Release date',
    name: 'release',
    controller: picker,
  );
}
