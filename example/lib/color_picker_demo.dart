import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class ColorPickerDemo extends StatefulComponent {
  const ColorPickerDemo({super.key});
  @override
  State<ColorPickerDemo> createState() => _Demo();
}

class _Demo extends State<ColorPickerDemo> {
  final c = ColorPickerController(initial: '#187961');
  @override
  Component build(BuildContext context) => SdkColorPicker(
    id: 'build-accent',
    label: 'Build accent',
    controller: c,
    name: 'accent',
    swatches: const ['#187961', '#2158ad', '#c75520'],
  );
}
