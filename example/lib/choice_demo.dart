import 'package:jaspr/jaspr.dart';
import 'package:jaspr/dom.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class ChoiceDemo extends StatefulComponent {
  const ChoiceDemo({super.key});
  @override
  State<ChoiceDemo> createState() => _DemoState();
}

class _DemoState extends State<ChoiceDemo> {
  final delivery = RadioController(
    ['Standard', 'Express', 'Pickup'],
    initial: 'Standard',
    disabledItems: {'Express'},
  );
  final period = SegmentedControlController([
    "Day",
    "Week",
    "Month",
  ], initial: "Week");
  late final toolbar = ToolbarController([
    ToolbarGroup('Report actions', [
      ToolbarItem.button('reset', 'Reset period', onActivate: period.reset),
      const ToolbarItem.button('export', 'Export', disabled: true),
    ]),
    const ToolbarSeparator(),
    const ToolbarItem.input('filter', 'Filter reports', initial: 'Reports'),
    const ToolbarItem.link('period', 'Report period', href: '#period'),
  ]);
  final rating = RatingController(initial: 3, deselectable: true);
  @override
  Component build(BuildContext context) => div([
    h2([.text('Radio')]),
    SdkRadioGroup(
      id: 'delivery',
      label: 'Delivery method',
      controller: delivery,
      name: 'delivery',
      itemBuilder: (v, checked) => Component.text(v),
    ),
    h2([.text('Toolbar')]),
    SdkToolbar(id: 'report-tools', label: 'Report tools', controller: toolbar),
    h2([.text('Segmented Control')]),
    form([
      SdkSegmentedControl(
        controller: period,
        id: 'period',
        label: 'Report period',
        name: 'period',
        followHover: true,
        itemBuilder: (value, checked) => Component.text(value),
      ),
      button(type: ButtonType.reset, [.text('Reset period')]),
    ]),
    h2([.text('Rating')]),
    SdkRating.stars(
      id: 'rating',
      label: 'Product rating',
      controller: rating,
      name: 'rating',
      starBuilder: (star) => span(
        attributes: {'aria-hidden': 'true', 'class': 'rating-star'},
        [.text('★')],
      ),
    ),
  ]);
}
