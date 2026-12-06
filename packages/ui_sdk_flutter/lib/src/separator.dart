import 'package:flutter/widgets.dart';

import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'primitive.dart';

/// A line that separates content, horizontally or vertically.
class SdkSeparator extends StatelessWidget {
  const SdkSeparator({
    super.key,
    this.vertical = false,
    this.decorative = false,
    this.label = 'Separator',
    this.thickness = 1,
    this.builder,
    this.color = const Color(0xff888888),
  });
  final bool vertical, decorative;
  final String label;
  final double thickness;
  final Color color;
  final Widget Function(SeparatorRoot state)? builder;
  @override
  Widget build(BuildContext context) => SdkPrimitive(
    definition: separatorPrimitive,
    options: (
      orientation: vertical
          ? SeparatorOrientation.vertical
          : SeparatorOrientation.horizontal,
      decorative: decorative,
    ),
    builder: (instance) {
      final root = instance.parts.root.resolve(null);
      final line =
          builder?.call(root) ??
          ColoredBox(
            color: color,
            child: SizedBox(
              width: vertical ? thickness : double.infinity,
              height: vertical ? double.infinity : thickness,
            ),
          );
      return root.decorative
          ? ExcludeSemantics(child: line)
          : Semantics(
              container: true,
              excludeSemantics: true,
              label: label,
              child: line,
            );
    },
  );
}
