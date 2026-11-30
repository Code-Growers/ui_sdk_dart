import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Displays the original label and emphasizes the portions that match.
class SdkMatchedText extends StatelessWidget {
  const SdkMatchedText(
    this.text, {
    required this.query,
    this.mode = TextMatchMode.contains,
    this.matchStyle = const TextStyle(fontWeight: FontWeight.bold),
    super.key,
  });

  final String text, query;
  final TextMatchMode mode;
  final TextStyle matchStyle;

  @override
  Widget build(BuildContext context) {
    final parts = matchSegments(text, matchRanges(text, query, mode));
    return Text.rich(
      TextSpan(
        children: [
          for (final part in parts)
            TextSpan(text: part.text, style: part.match ? matchStyle : null),
        ],
      ),
      semanticsLabel: text,
    );
  }
}
