import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class DialogDemo extends StatefulComponent {
  const DialogDemo({super.key});
  @override
  State<DialogDemo> createState() => _DemoState();
}

class _DemoState extends State<DialogDemo> {
  final dialog = DialogController<String, String>();
  @override
  Component build(BuildContext context) => SdkDialog(
    id: 'release-dialog',
    title: 'Release details',
    trigger: 'View release',
    payload: 'Draft',
    controller: dialog,
    content: (status) => p([.text('Status · $status')]),
  );
}
