import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'primitive.dart';
import 'trigger_menu.dart';

/// Hosts a typed [triggerMenuPrimitive]: its editor, positioned suggestion
/// list, keyboard choice, loading and empty states as in [SdkTriggerMenu].
class SdkTriggerMenuPart extends StatelessWidget {
  const SdkTriggerMenuPart({
    super.key,
    this.shortcut = 'ctrl+space',
    this.itemBuilder,
    this.editorBuilder,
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

  final String? shortcut;
  final Widget Function(SelectOption item, bool highlighted)? itemBuilder;
  final WidgetBuilder? editorBuilder;
  final bool keepMounted;
  final String pendingAnnouncement, emptyLabel, loadingLabel, errorLabel;
  final PopupSide side;
  final PopupAlign align;
  final double gap, alignOffset;
  final ValueChanged<bool>? onOpenChangeComplete;

  @override
  Widget build(BuildContext context) {
    final api = triggerMenuPrimitive.of(context).api;
    return SdkTriggerMenu(
      label: api.options.label,
      controller: api.controller,
      shortcut: shortcut,
      itemBuilder: itemBuilder,
      editorBuilder: editorBuilder,
      keepMounted: keepMounted,
      pendingAnnouncement: pendingAnnouncement,
      side: side,
      align: align,
      gap: gap,
      alignOffset: alignOffset,
      emptyLabel: emptyLabel,
      loadingLabel: loadingLabel,
      errorLabel: errorLabel,
      onOpenChangeComplete: onOpenChangeComplete,
      observe: false,
    );
  }
}
