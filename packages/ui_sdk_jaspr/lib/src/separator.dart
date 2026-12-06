import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'primitive.dart';

class SdkSeparator extends StatelessComponent {
  const SdkSeparator({
    super.key,
    this.vertical = false,
    this.decorative = false,
    this.classes,
    this.builder,
  });
  final bool vertical, decorative;
  final String? classes;
  final Component Function(Map<String, String> attributes, SeparatorRoot state)?
  builder;
  @override
  Component build(BuildContext context) => SdkPrimitive(
    definition: separatorPrimitive,
    options: (
      orientation: vertical
          ? SeparatorOrientation.vertical
          : SeparatorOrientation.horizontal,
      decorative: decorative,
    ),
    builder: (instance) {
      final state = instance.parts.root.resolve(null);
      final attrs = {
        'data-slot': 'separator',
        'role': state.decorative ? 'none' : 'separator',
        'data-orientation': state.orientation.name,
        if (!state.decorative) 'aria-orientation': state.orientation.name,
      };
      return builder?.call(attrs, state) ??
          div(classes: classes, attributes: attrs, []);
    },
  );
}
