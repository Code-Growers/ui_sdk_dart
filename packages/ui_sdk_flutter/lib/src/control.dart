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

class SdkActionControl extends StatelessWidget {
  const SdkActionControl({
    super.key,
    this.label,
    this.hint,
    this.selected,
    required this.activate,
    required this.child,
    this.checked,
    this.mixed,
    this.toggled,
    this.expanded,
    this.button,
    this.linkUrl,
    this.link,
    this.focusableWhenDisabled = false,
    this.autofocus = false,
    this.focusNode,
  });
  final FocusNode? focusNode;
  final String? label, hint;
  final bool? selected;
  final bool focusableWhenDisabled, autofocus;
  final VoidCallback? activate;
  final bool? checked, mixed, toggled, expanded, button, link;
  final Uri? linkUrl;
  final Widget child;
  void dispatch(ChangeSource source) {
    final callback = activate;
    if (callback != null) withActivationSource(source, callback);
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
    enabled: activate != null,
    onTap: activate == null ? null : () => dispatch(ChangeSource.virtual),
    child: FocusableActionDetector(
      autofocus: autofocus,
      focusNode: focusNode,
      enabled: activate != null || focusableWhenDisabled,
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
      child: GestureDetector(
        excludeFromSemantics: true,
        onTapUp: activate == null
            ? null
            : (event) => dispatch(activationSource(event.kind)),
        child: child,
      ),
    ),
  );
}
