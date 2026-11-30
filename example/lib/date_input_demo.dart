import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class DateInputDemo extends StatefulComponent {
  const DateInputDemo({super.key});
  @override
  State<DateInputDemo> createState() => _DemoState();
}

class _DemoState extends State<DateInputDemo> {
  final date = DateInputController(initial: '2024-02-29');
  @override
  Component build(BuildContext context) => SdkDateInput(
    id: 'start-date',
    label: 'Start date',
    name: 'start',
    controller: date,
  );
}
