import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:flutter/services.dart';

ChangeSource activationSource(PointerDeviceKind? kind) => switch (kind) {
  PointerDeviceKind.touch => ChangeSource.touch,
  PointerDeviceKind.stylus ||
  PointerDeviceKind.invertedStylus => ChangeSource.pen,
  PointerDeviceKind.mouse || PointerDeviceKind.trackpad => ChangeSource.mouse,
  _ => ChangeSource.virtual,
};

T withActivationSource<T>(ChangeSource source, T Function() activate) =>
    withChangeSource(
      currentChangeSource == ChangeSource.agent ? ChangeSource.agent : source,
      activate,
    );

ActionInput activationInput([Object? event]) {
  final keyboard = HardwareKeyboard.instance;
  return ActionInput(
    event: event,
    control: keyboard.isControlPressed,
    meta: keyboard.isMetaPressed,
    alt: keyboard.isAltPressed,
    shift: keyboard.isShiftPressed,
  );
}

/// The address a link's semantics report, which the web renders as an anchor,
/// or null when [safeHref] refuses it.
Uri? semanticLinkUrl(String? href) {
  final safe = safeHref(href);
  return safe == null ? null : Uri.tryParse(safe);
}

/// Gives a custom widget the semantics, focus and agent actions of a control.
class SdkActionControl extends StatelessWidget {
  const SdkActionControl({
    super.key,
    this.label,
    this.hint,
    this.selected,
    this.activate,
    this.activateWithInput,
    required this.child,
    this.checked,
    this.mixed,
    this.toggled,
    this.expanded,
    this.button,
    this.linkUrl,
    this.link,
    this.focusableWhenDisabled = false,
    this.pointerActivation = true,
    this.autofocus = false,
    this.focusNode,
  }) : assert(activate == null || activateWithInput == null);
  final FocusNode? focusNode;
  final String? label, hint;
  final bool? selected;
  final bool focusableWhenDisabled, autofocus;

  /// Set false when a gesture recognizer on the child owns pointer activation.
  final bool pointerActivation;
  final VoidCallback? activate;
  final void Function(ActionInput input)? activateWithInput;
  bool get enabled => activate != null || activateWithInput != null;
  final bool? checked, mixed, toggled, expanded, button, link;
  final Uri? linkUrl;
  final Widget child;
  void dispatch(ChangeSource source, [Object? event]) {
    withActivationSource(source, () {
      if (activateWithInput case final callback?) {
        callback(activationInput(event));
      } else {
        activate?.call();
      }
    });
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    hint: hint,
    selected: selected,
    button: button,
    link: link,
    linkUrl: linkUrl,
    checked: checked,
    mixed: mixed,
    toggled: toggled,
    expanded: expanded,
    enabled: enabled,
    onTap: enabled ? () => dispatch(ChangeSource.virtual) : null,
    child: FocusableActionDetector(
      autofocus: autofocus,
      focusNode: focusNode,
      enabled: enabled || focusableWhenDisabled,
      shortcuts: {
        if (link != true)
          const SingleActivator(LogicalKeyboardKey.space):
              const ActivateIntent(),
        const SingleActivator(LogicalKeyboardKey.enter): const ActivateIntent(),
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            dispatch(ChangeSource.keyboard);
            return null;
          },
        ),
      },
      child: !pointerActivation
          ? child
          : GestureDetector(
              excludeFromSemantics: true,
              onTapUp: enabled
                  ? (event) => dispatch(activationSource(event.kind), event)
                  : null,
              child: child,
            ),
    ),
  );
}
