import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class MenuDemo extends StatefulComponent {
  const MenuDemo({super.key});
  @override
  State<MenuDemo> createState() => _Demo();
}

class _Demo extends State<MenuDemo> {
  final file = SdkMenuController(const [
    MenuEntry(
      'pin',
      'Pin build',
      kind: MenuEntryKind.checkbox,
      closeOnSelect: false,
    ),
    MenuEntry(
      'export',
      'Export',
      kind: MenuEntryKind.submenu,
      children: [MenuEntry('json', 'JSON'), MenuEntry('csv', 'CSV')],
    ),
  ]);
  final view = SdkMenuController(const [
    MenuEntry(
      'summary',
      'Summary',
      kind: MenuEntryKind.radio,
      group: 'view',
      initialChecked: true,
    ),
    MenuEntry('details', 'Details', kind: MenuEntryKind.radio, group: 'view'),
  ]);
  late final bar = MenubarController([
    MenubarEntry('file', 'File', file),
    MenubarEntry('view', 'View', view),
  ]);
  final navigation = NavigationMenuController(const [
    NavigationItem(
      'workspace',
      'Workspace',
      links: [
        NavigationLink('panels', 'Panels', '#build-workspace'),
        NavigationLink('log', 'Log', '#build-log'),
      ],
    ),
    NavigationItem('message', 'Review message', href: '#build-message'),
  ]);
  @override
  void dispose() {
    navigation.dispose();
    bar.dispose();
    file.dispose();
    view.dispose();
    super.dispose();
  }

  @override
  Component build(BuildContext context) => div([
    SdkMenubar(id: 'build-menu', label: 'Build actions', controller: bar),
    h2([.text('Navigation Menu')]),
    SdkNavigationMenu(
      id: 'build-navigation',
      label: 'Project navigation',
      controller: navigation,
    ),
  ]);
}
