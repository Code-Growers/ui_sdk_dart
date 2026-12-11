import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'control.dart' show withActivationSource, activationSource;

/// One button inside a toggle group, with roving focus and pressed state.
class GroupedToggleControl extends StatelessWidget {
  const GroupedToggleControl({
    required this.node,
    required this.tabStop,
    required this.pressed,
    this.mixed = false,
    required this.disabled,
    required this.didFocus,
    required this.move,
    required this.activate,
    required this.child,
  });
  final FocusNode node;
  final bool tabStop, pressed, mixed, disabled;
  final VoidCallback didFocus;
  final bool Function(String key, {bool rtl, bool modified}) move;
  final void Function(Object? event) activate;
  final Widget child;

  void press(ChangeSource source, [Object? event]) {
    if (disabled) return;
    if (node.canRequestFocus) {
      node.requestFocus();
      // The next microtask updates Flutter focus. Callbacks can already read the tab stop.
      didFocus();
    }
    withActivationSource(source, () => activate(event));
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    toggled: mixed ? null : pressed,
    mixed: mixed ? true : null,
    enabled: !disabled,
    onTap: disabled ? null : () => press(ChangeSource.virtual),
    child: Focus(
      focusNode: node,
      skipTraversal: !tabStop,
      onFocusChange: (focused) {
        if (focused) didFocus();
      },
      onKeyEvent: (_, event) {
        if (event is KeyUpEvent) return KeyEventResult.ignored;
        final key = event.logicalKey;
        if (key == LogicalKeyboardKey.space ||
            key == LogicalKeyboardKey.enter) {
          if (event is KeyDownEvent) press(ChangeSource.keyboard, event);
          return KeyEventResult.handled;
        }
        final direction = {
          LogicalKeyboardKey.arrowUp: 'ArrowUp',
          LogicalKeyboardKey.arrowDown: 'ArrowDown',
          LogicalKeyboardKey.arrowLeft: 'ArrowLeft',
          LogicalKeyboardKey.arrowRight: 'ArrowRight',
          LogicalKeyboardKey.home: 'Home',
          LogicalKeyboardKey.end: 'End',
        }[key];
        final kb = HardwareKeyboard.instance;
        return direction != null &&
                move(
                  direction,
                  rtl: Directionality.of(context) == TextDirection.rtl,
                  modified:
                      kb.isShiftPressed ||
                      kb.isMetaPressed ||
                      kb.isControlPressed ||
                      kb.isAltPressed,
                )
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      },
      child: GestureDetector(
        excludeFromSemantics: true,
        onTapUp: disabled
            ? null
            : (details) => press(activationSource(details.kind), details),
        child: child,
      ),
    ),
  );
}
