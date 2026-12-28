import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Marks a modal focus region that shares its Navigator route with the page.
class ShortcutLayer extends InheritedWidget {
  const ShortcutLayer({required this.owner, required super.child});
  final Object? owner;
  @override
  bool updateShouldNotify(ShortcutLayer old) => old.owner != owner;
}

/// Marks content that handles Escape itself while [takes] is true, like a
/// toast. Trigger shortcuts hear keys before the focused widget does, so they
/// leave that Escape to it.
class EscapeOwner extends InheritedWidget {
  const EscapeOwner({super.key, required this.takes, required super.child});
  final bool takes;
  @override
  bool updateShouldNotify(EscapeOwner old) => old.takes != takes;

  static bool ownsFocus() =>
      FocusManager.instance.primaryFocus?.context
          ?.getInheritedWidgetOfExactType<EscapeOwner>()
          ?.takes ==
      true;
}

bool shortcutLayerActive(
  BuildContext owner, {
  bool Function(Object)? allowLayer,
}) {
  if (ModalRoute.of(owner)?.isCurrent == false) return false;
  final focused = FocusManager.instance.primaryFocus?.context;
  final active = focused?.getInheritedWidgetOfExactType<ShortcutLayer>()?.owner;
  return active == null ||
      identical(
        active,
        owner.getInheritedWidgetOfExactType<ShortcutLayer>()?.owner,
      ) ||
      allowLayer?.call(active) == true;
}

/// Whether a modal popup or another route covers [owner], also one on a
/// navigator around its own.
bool behindModal(BuildContext owner) {
  if (!shortcutLayerActive(owner)) return true;
  BuildContext? context = owner;
  while (context != null) {
    final route = ModalRoute.of(context);
    if (route?.isCurrent == false) return true;
    context = route?.navigator?.context;
  }
  return false;
}

final _openingModals = <Object>{};

/// Notes that a modal popup opened, which covers the page only once the next
/// frame shows it and moves focus into it.
void noteModalOpening() {
  final opening = Object();
  _openingModals.add(opening);
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => _openingModals.remove(opening),
  );
}

/// Whether a modal popup opened that the next frame shows. An app that draws
/// no frames, like one in the background, doesn't wait for it.
bool modalIsOpening() =>
    _openingModals.isNotEmpty && WidgetsBinding.instance.framesEnabled;

/// Runs the keyboard shortcuts registered in an [SdkShortcutRegistry] for the
/// widgets below it.
class SdkShortcutHost extends StatefulWidget {
  const SdkShortcutHost({
    super.key,
    required this.registry,
    required this.child,
  });
  final SdkShortcutRegistry registry;
  final Widget child;
  @override
  State<SdkShortcutHost> createState() => _ShortcutHost();
}

class _ShortcutHost extends State<SdkShortcutHost> {
  // A press that hasn't bubbled up to this host, like one a focused control
  // handled. It ends a sequence typed so far, as any other key does.
  ShortcutPress? missed;

  bool hear(KeyEvent event) {
    if (event is KeyDownEvent) {
      if (missed case final press?) widget.registry.interrupt(press);
      missed = shortcutPress(event);
    }
    return false;
  }

  bool available() => mounted && shortcutLayerActive(context);

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(hear);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(hear);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    onKeyEvent: (_, event) {
      if (!available() || event is KeyUpEvent) return KeyEventResult.ignored;
      if (identical(missed?.event, event)) missed = null;
      return dispatchShortcut(widget.registry, event, available: available)
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    },
    child: widget.child,
  );
}

final _handledShortcuts = Expando<bool>();

/// Focus handlers and global bindings may receive the same physical key event.
bool dispatchShortcut(
  SdkShortcutRegistry registry,
  KeyEvent event, {
  bool Function()? available,
}) {
  if (_handledShortcuts[event] == true) {
    registry.interrupt(shortcutPress(event));
    return true;
  }
  if (!registry.dispatch(
    shortcutPress(event),
    apple: appleShortcuts,
    available: available,
  )) {
    return false;
  }
  _handledShortcuts[event] = true;
  return true;
}

bool get appleShortcuts =>
    defaultTargetPlatform == TargetPlatform.macOS ||
    defaultTargetPlatform == TargetPlatform.iOS;
ShortcutPress shortcutPress(KeyEvent event) {
  final keyboard = HardwareKeyboard.instance;
  final focus = FocusManager.instance.primaryFocus?.context;
  final editor = focus?.findAncestorStateOfType<EditableTextState>();
  final composition = editor?.textEditingValue.composing;
  final key = event.logicalKey.keyLabel.replaceAll(' ', '');
  final usage = event.physicalKey.usbHidUsage;
  final code = switch (usage) {
    >= 0x70004 && <= 0x7001d =>
      "Key${String.fromCharCode(65 + usage - 0x70004)}",
    >= 0x7001e && <= 0x70027 => "Digit${(usage - 0x7001d) % 10}",
    0x7002d => 'Minus',
    0x7002e => 'Equal',
    0x7002f => 'BracketLeft',
    0x70030 => 'BracketRight',
    0x70031 => 'Backslash',
    0x70033 => 'Semicolon',
    0x70034 => 'Quote',
    0x70035 => 'Backquote',
    0x70036 => 'Comma',
    0x70037 => 'Period',
    0x70038 => 'Slash',
    _ => "",
  };
  return ShortcutPress(
    event.logicalKey == LogicalKeyboardKey.enter
        ? 'Enter'
        : event.character ??
              (event.logicalKey == LogicalKeyboardKey.space ? ' ' : key),
    code: code,
    event: event,
    control: keyboard.isControlPressed,
    meta: keyboard.isMetaPressed,
    alt: keyboard.isAltPressed,
    shift: keyboard.isShiftPressed,
    repeat: event is KeyRepeatEvent,
    inInput: editor != null,
    composing:
        composition != null && composition.isValid && !composition.isCollapsed,
  );
}

// Triggers, menus and commands hear keys wherever focus is, and share the
// sequences typed.
final _globalShortcuts = <ShortcutCandidate>[];
final _globalDispatcher = ShortcutDispatcher();

/// Gives an editor's modified Enter to an eligible shortcut before submitting.
bool dispatchEditorShortcut(BuildContext context, KeyEvent event) {
  if (_handledShortcuts[event] == true) return true;
  var handled = false;
  context.visitAncestorElements((element) {
    final widget = element.widget;
    if (widget is SdkShortcutHost && shortcutLayerActive(element)) {
      handled = dispatchShortcut(
        widget.registry,
        event,
        available: () => element.mounted && shortcutLayerActive(element),
      );
    }
    return !handled;
  });
  return handled || _dispatchGlobal(event);
}

bool _dispatchGlobal(KeyEvent event) {
  if (_handledShortcuts[event] == true) return true;
  if (event is KeyUpEvent) return false;
  final press = shortcutPress(event);
  if (event.logicalKey == LogicalKeyboardKey.escape &&
      EscapeOwner.ownsFocus()) {
    _globalDispatcher.interrupt(press);
    return false;
  }
  if (!_globalDispatcher.dispatch(
    press,
    _globalShortcuts.reversed.toList(),
    apple: appleShortcuts,
  )) {
    return false;
  }
  _handledShortcuts[event] = true;
  return true;
}

/// Runs the shortcuts of [registry] wherever focus is, while [available]
/// allows it. Returns an unregister callback. The most recently bound eligible
/// trigger wins.
void Function() registerTriggerShortcut(
  SdkShortcutRegistry registry, {
  required bool Function() available,
}) {
  if (_globalShortcuts.isEmpty) {
    HardwareKeyboard.instance.addHandler(_dispatchGlobal);
  }
  final entry = (registry: registry, available: available);
  _globalShortcuts.add(entry);
  return () {
    if (_globalShortcuts.remove(entry) && _globalShortcuts.isEmpty) {
      HardwareKeyboard.instance.removeHandler(_dispatchGlobal);
    }
  };
}
