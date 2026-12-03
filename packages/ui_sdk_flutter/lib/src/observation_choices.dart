import 'package:flutter/widgets.dart';

bool excludesObservedChoice(Widget widget) =>
    widget is ExcludeSemantics && widget.excluding ||
    widget is Offstage && widget.offstage ||
    widget is Semantics && widget.properties.hidden == true;

String mountedChoiceLabel(BuildContext context) {
  final words = <String>[];
  void collect(Element element) {
    final child = element.widget;
    if (excludesObservedChoice(child)) return;
    if (child is Semantics) {
      final label = child.properties.label;
      if (label != null && label.isNotEmpty) words.add(label);
      if (child.excludeSemantics) return;
    }
    if (child is RichText) {
      final text = child.text.toPlainText(includePlaceholders: false).trim();
      if (text.isNotEmpty) words.add(text);
      return;
    }
    element.visitChildElements(collect);
  }

  context.visitChildElements(collect);
  return words.join(' ');
}

/// Uses the mounted row's text when available, including custom option builders.
String choiceSearchLabel(BuildContext? context, String fallback) {
  if (context == null) return fallback;
  final label = mountedChoiceLabel(context);
  return label.isEmpty ? fallback : label;
}
