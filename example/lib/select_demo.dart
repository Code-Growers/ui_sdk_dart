import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class SelectDemo extends StatefulComponent {
  const SelectDemo({super.key});
  @override
  State<SelectDemo> createState() => _SelectDemoState();
}

class _SelectDemoState extends State<SelectDemo> {
  final controller = SelectController(const [
    SelectOption('draft', 'Draft'),
    SelectOption('review', 'In review', disabled: true),
    SelectOption('ready', 'Ready'),
    SelectOption('released', 'Released'),
  ], initial: 'draft');
  @override
  Component build(BuildContext context) => SdkSelect(
    id: 'status',
    label: 'Release status',
    searchLabel: 'Filter statuses',
    placeholder: 'Choose a status',
    controller: controller,
    optionBuilder: (option, _, _) =>
        SdkMatchedText(option.label, query: controller.query),
  );
}
