import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class PopoverDemo extends StatefulComponent {
  const PopoverDemo({super.key});
  @override
  State<PopoverDemo> createState() => _Demo();
}

class _Demo extends State<PopoverDemo> {
  final details = PopoverController<String, void>();
  final tip = TooltipController<void>(toggleable: true);
  final card = HoverCardController<String>();
  @override
  Component build(BuildContext context) => div([
    SdkPopover(
      controller: details,
      id: 'build-details',
      label: 'Build details',
      trigger: 'Show build details',
      payload: 'Release build',
      content: (name) => div([
        p([.text(name ?? 'Build')]),
        button(
          type: ButtonType.button,
          onClick: () => details.close(reason: PopupReason.closePress),
          [.text('Close details')],
        ),
      ]),
    ),
    h2([.text('Tooltip')]),
    SdkTooltip(
      id: 'build-tip',
      controller: tip,
      trigger: 'Build duration',
      message: 'Elapsed time from checkout to artifact.',
    ),
    h2([.text('Hover Card')]),
    SdkHoverCard(
      id: 'trace-preview',
      controller: card,
      trigger: 'Build trace',
      href: '#build-trace',
      payload: 'Release build',
      content: (name) => div([
        p([.text(name!)]),
        a(href: '#build-trace', [.text('View trace')]),
      ]),
    ),
  ]);
}
