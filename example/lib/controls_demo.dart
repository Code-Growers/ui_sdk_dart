import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class ControlsDemo extends StatefulComponent {
  const ControlsDemo({super.key});
  @override
  State<ControlsDemo> createState() => _ControlsDemoState();
}

class _ControlsDemoState extends State<ControlsDemo> {
  CheckState review = CheckState.mixed;
  bool notifications = false, pinned = false, expanded = false;
  final sections = ToggleGroupController(
    const [
      ToggleItem('summary', 'Summary'),
      ToggleItem('metrics', 'Metrics', disabled: true),
      ToggleItem('log', 'Log'),
    ],
    multiple: true,
    initial: const ['log'],
  );
  @override
  void dispose() {
    sections.dispose();
    super.dispose();
  }

  @override
  Component build(BuildContext context) => div(classes: 'control-examples', [
    SdkCheckbox(
      value: review,
      onChanged: (v) => setState(() => review = v),
      child: Component.text('Reviewed'),
    ),
    SdkSwitch(
      checked: notifications,
      onChanged: (v) => setState(() => notifications = v),
      child: Component.text('Notifications'),
    ),
    SdkToggle(
      pressed: pinned,
      onChanged: (v) => setState(() => pinned = v),
      child: Component.text('Pin release'),
    ),
    SdkToggleGroup(
      id: 'release-sections',
      label: 'Visible release sections',
      controller: sections,
    ),
    SdkCollapsible(
      id: 'release-details',
      expanded: expanded,
      onChanged: (v) => setState(() => expanded = v),
      trigger: Component.text('Release details'),
      content: p([.text('Changes are ready for review.')]),
    ),
  ]);
}
