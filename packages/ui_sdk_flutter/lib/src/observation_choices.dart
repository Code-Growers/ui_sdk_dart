import 'package:flutter/widgets.dart';

bool excludesObservedChoice(Widget widget) =>
    widget is ExcludeSemantics && widget.excluding ||
    widget is Offstage && widget.offstage ||
    widget is Semantics && widget.properties.hidden == true;

/// Reads the visible subtree of a mounted choice. A null result means the
/// subtree is absent from semantics, while a visible unnamed choice has an empty label.
({String label, bool disabled})? mountedChoiceDetails(
  BuildContext context, {
  bool Function(Widget)? exclude,
}) {
  final words = <String>[];
  bool visible = false;
  bool? enabled;
  void collect(Element element) {
    final child = element.widget;
    if (excludesObservedChoice(child) || exclude?.call(child) == true) return;
    if (child is Semantics) {
      enabled ??= child.properties.enabled;
      final label = child.properties.label;
      if (label != null && label.isNotEmpty) {
        words.add(label);
        visible = true;
      }
      if (child.excludeSemantics) {
        visible = true;
        return;
      }
    }
    if (child is RichText) {
      final text = child.text.toPlainText(includePlaceholders: false).trim();
      if (text.isNotEmpty) words.add(text);
      visible = true;
      return;
    }
    var leaf = true;
    element.visitChildElements((descendant) {
      leaf = false;
      collect(descendant);
    });
    if (leaf && child is RenderObjectWidget) visible = true;
  }

  context.visitChildElements(collect);
  return visible ? (label: words.join(' '), disabled: enabled == false) : null;
}

String mountedChoiceLabel(BuildContext context) =>
    mountedChoiceDetails(context)?.label ?? '';

/// Uses the mounted row's text when available, including custom option builders.
String choiceSearchLabel(BuildContext? context, String fallback) {
  if (context == null) return fallback;
  final label = mountedChoiceLabel(context);
  return label.isEmpty ? fallback : label;
}
