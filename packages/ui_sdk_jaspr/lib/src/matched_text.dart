import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Displays the original label and marks the portions that match a query.
class SdkMatchedText extends StatelessComponent {
  const SdkMatchedText(
    this.text, {
    required this.query,
    this.mode = TextMatchMode.contains,
    super.key,
  });

  final String text, query;
  final TextMatchMode mode;

  @override
  Component build(BuildContext context) {
    final parts = matchSegments(text, matchRanges(text, query, mode));
    return Component.fragment([
      for (final part in parts)
        if (part.match)
          Component.element(
            tag: 'mark',
            attributes: const {'data-slot': 'item-text-match'},
            children: [.text(part.text)],
          )
        else
          .text(part.text),
    ]);
  }
}
