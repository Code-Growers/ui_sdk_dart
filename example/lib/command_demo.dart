import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class CommandDemo extends StatefulComponent {
  const CommandDemo({super.key});
  @override
  State<CommandDemo> createState() => _Demo();
}

class _Demo extends State<CommandDemo> {
  String last = '';
  late final c = CommandController(const [
    CommandItem(
      'build',
      'Build',
      children: [
        CommandItem('log', 'Show log'),
        CommandItem('report', 'Show report', shortcut: 'mod+shift+y'),
      ],
    ),
    CommandItem('clear', 'Clear results'),
  ], onAction: (id) => setState(() => last = id));
  final shortcuts = SdkShortcutRegistry();
  late final void Function() unregister;
  @override
  void initState() {
    super.initState();
    unregister = c.registerShortcuts(shortcuts);
  }

  @override
  void dispose() {
    unregister();
    super.dispose();
  }

  @override
  Component build(BuildContext context) => SdkShortcutHost(
    registry: shortcuts,
    child: div([
      SdkCommand(id: 'build-command', label: 'Search commands', controller: c),
      if (last.isNotEmpty) p([.text('Selected $last')]),
    ]),
  );
}
