import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class DrawerDemo extends StatefulComponent {
  const DrawerDemo({super.key});
  @override
  State<DrawerDemo> createState() => _Demo();
}

class _Demo extends State<DrawerDemo> {
  final c = DrawerController<void, void>(
    points: const [DrawerSnap.pixels(200), DrawerSnap.fraction(.6)],
  );
  @override
  Component build(BuildContext context) => SdkDrawer<void, void>(
    id: 'build-drawer',
    title: 'Build details',
    trigger: 'Show build details',
    controller: c,
    content: (_) => p([.text('All stages passed.')]),
  );
}
