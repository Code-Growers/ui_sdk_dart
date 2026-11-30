import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class ToastDemo extends StatefulComponent {
  const ToastDemo({super.key});
  @override
  State<ToastDemo> createState() => _Demo();
}

class _Demo extends State<ToastDemo> {
  final queue = Toaster();
  @override
  Component build(BuildContext context) => div([
    button(
      id: 'notify-build',
      type: ButtonType.button,
      onClick: () => queue.show(
        'Build finished',
        type: ToastType.success,
        description: 'The release artifact is ready.',
      ),
      [.text('Show build notification')],
    ),
    SdkToastRegion(id: 'build-notifications', toaster: queue),
  ]);
}
