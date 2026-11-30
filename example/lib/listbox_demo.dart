import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class ListboxDemo extends StatefulComponent {
  const ListboxDemo({super.key});
  @override
  State<ListboxDemo> createState() => _DemoState();
}

class _DemoState extends State<ListboxDemo> {
  final list = ListboxController(
    const [
      SelectOption('draft', 'Draft'),
      SelectOption('review', 'In review', disabled: true),
      SelectOption('ready', 'Ready'),
      SelectOption('released', 'Released'),
    ],
    multiple: true,
    initial: ['draft'],
  );
  @override
  Component build(BuildContext context) => SdkListbox(
    id: 'state-filter',
    label: 'Release states',
    controller: list,
    name: 'state',
  );
}
