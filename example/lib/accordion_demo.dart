import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class AccordionDemo extends StatefulComponent {
  const AccordionDemo({super.key});
  @override
  State<AccordionDemo> createState() => _DemoState();
}

class _DemoState extends State<AccordionDemo> {
  final controller = AccordionController(
    ['Draft', 'Ready'],
    initial: ['Draft'],
  );
  @override
  Component build(BuildContext context) => SdkAccordion(
    id: 'release-stages',
    controller: controller,
    hiddenUntilFound: true,
    triggerBuilder: (item, open) => Component.text(item),
    panelBuilder: (item) => Component.text(
      item == 'Draft'
          ? 'The release is being prepared.'
          : 'The release can be published.',
    ),
  );
}
