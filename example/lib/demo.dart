import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class TabsDemo extends StatefulComponent {
  const TabsDemo({super.key});
  @override
  State<TabsDemo> createState() => _DemoState();
}

class _DemoState extends State<TabsDemo> {
  final tabs = TabsController(
    ['Overview', 'Draft', 'Keyboard'],
    disabled: {'Draft'},
    activation: TabsActivation.manual,
  );
  @override
  Component build(BuildContext context) => SdkTabs(
    id: 'demo',
    label: 'Tabs demo',
    controller: tabs,
    tabLabel: (v) => v,
    panel: (v) => p([
      .text(
        v == 'Overview'
            ? 'Use the arrow keys to move focus, then press Enter to select a tab.'
            : v == 'Keyboard'
            ? 'Home and End move to the first and last tabs.'
            : 'Draft content.',
      ),
    ]),
  );
}
