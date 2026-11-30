import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class ResizableDemo extends StatefulComponent {
  const ResizableDemo({super.key});
  @override
  State<ResizableDemo> createState() => _Demo();
}

class _Demo extends State<ResizableDemo> {
  final split = ResizableController(const [
    ResizablePanel(
      'files',
      initial: PanelSize(35),
      min: PanelSize.pixels(100),
      collapsible: true,
    ),
    ResizablePanel('preview', min: PanelSize(20)),
  ], autoSaveId: 'build-workspace');
  @override
  Component build(BuildContext context) => SdkResizable(
    id: 'build-workspace',
    controller: split,
    handleLabel: (_) => 'File list width',
    panelBuilder: (p) =>
        div([.text(p.id == 'files' ? 'Build files' : 'Artifact preview')]),
  );
}
