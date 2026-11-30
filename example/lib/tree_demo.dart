import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class TreeDemo extends StatefulComponent {
  const TreeDemo({super.key});
  @override
  State<TreeDemo> createState() => _TreeDemoState();
}

class _TreeDemoState extends State<TreeDemo> {
  final controller = TreeController(
    [
      TreeItem(
        'src',
        'Source',
        children: [TreeItem('main', 'Main'), TreeItem('utils', 'Utilities')],
      ),
      TreeItem('test', 'Tests', children: [TreeItem('unit', 'Unit tests')]),
    ],
    checkable: true,
    mode: TreeMode.multiple,
    expanded: ['src'],
  );
  @override
  Component build(BuildContext context) => SdkTree(
    id: 'project-tree',
    label: 'Project files',
    controller: controller,
  );
}
