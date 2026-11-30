import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class ScrollAreaDemo extends StatefulComponent {
  const ScrollAreaDemo({super.key});
  @override
  State<ScrollAreaDemo> createState() => _Demo();
}

class _Demo extends State<ScrollAreaDemo> {
  final controller = ScrollAreaController(stickToEnd: true);
  int count = 12;
  @override
  Component build(BuildContext context) => div([
    SdkScrollArea(
      id: 'build-log',
      label: 'Build log',
      controller: controller,
      height: 120,
      endLabel: 'Latest entry',
      content: div([
        for (var i = 1; i <= count; i++) p([.text('Log entry $i')]),
      ]),
    ),
    button(type: ButtonType.button, onClick: () => setState(() => count++), [
      .text('Append log entry'),
    ]),
  ]);
}
