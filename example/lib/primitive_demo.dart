import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class PrimitiveDemo extends StatelessComponent {
  const PrimitiveDemo({super.key});
  @override
  Component build(BuildContext context) => SdkPrimitive(
    definition: togglePrimitive,
    options: const ToggleOptions(),
    builder: (instance) {
      final slot = instance.parts.root.resolve(null);
      return button(
        id: 'mute-toggle',
        type: ButtonType.button,
        attributes: {'aria-pressed': '${slot.pressed}'},
        onClick: slot.press,
        [.text(slot.pressed ? 'Unmute' : 'Mute')],
      );
    },
  );
}
