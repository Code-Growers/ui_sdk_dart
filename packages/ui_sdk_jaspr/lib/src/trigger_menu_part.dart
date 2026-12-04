import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'primitive.dart';
import 'trigger_menu.dart';

/// Hosts a typed [triggerMenuPrimitive]: its editor, positioned suggestion
/// list, keyboard choice, loading and empty states as in [SdkTriggerMenu].
class SdkTriggerMenuPart extends StatelessComponent {
  const SdkTriggerMenuPart({
    super.key,
    this.shortcut = 'ctrl+space',
    this.itemBuilder,
    this.editorBuilder,
    this.editorMultiline = false,
    this.name,
    this.container,
    this.keepMounted = false,
    this.pendingAnnouncement = 'Loading',
    this.side = PopupSide.bottom,
    this.align = PopupAlign.start,
    this.gap = 4,
    this.alignOffset = 0,
    this.emptyLabel = 'No suggestions',
    this.loadingLabel = 'Loading',
    this.errorLabel = 'Suggestions unavailable',
    this.onOpenChangeComplete,
  });

  final String? shortcut, name, container;
  final Component Function(SelectOption item, bool highlighted)? itemBuilder;
  final Component Function(Map<String, String> attributes)? editorBuilder;
  final bool editorMultiline, keepMounted;
  final String pendingAnnouncement, emptyLabel, loadingLabel, errorLabel;
  final PopupSide side;
  final PopupAlign align;
  final double gap, alignOffset;
  final void Function(bool open)? onOpenChangeComplete;

  @override
  Component build(BuildContext context) {
    final api = triggerMenuPrimitive.of(context).api;
    return SdkTriggerMenu(
      id: api.options.id,
      label: api.options.label,
      controller: api.controller,
      shortcut: shortcut,
      itemBuilder: itemBuilder,
      editorBuilder: editorBuilder,
      editorMultiline: editorMultiline,
      name: name,
      container: container,
      keepMounted: keepMounted,
      pendingAnnouncement: pendingAnnouncement,
      side: side,
      align: align,
      gap: gap,
      alignOffset: alignOffset,
      suggestionsLabel: api.options.label,
      emptyLabel: emptyLabel,
      loadingLabel: loadingLabel,
      errorLabel: errorLabel,
      onOpenChangeComplete: onOpenChangeComplete,
      observe: false,
    );
  }
}
