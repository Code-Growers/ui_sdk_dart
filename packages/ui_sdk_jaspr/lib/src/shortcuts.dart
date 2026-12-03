import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'dom_tree.dart';
import 'input_source.dart';

class SdkShortcutHost extends StatefulComponent {
  const SdkShortcutHost({
    super.key,
    required this.registry,
    this.child,
    this.anchors,
  });
  final SdkShortcutRegistry registry;
  final Component? child;

  /// Elements that own these bindings, including detached popup triggers.
  final Iterable<web.Element> Function()? anchors;
  @override
  State<SdkShortcutHost> createState() => _ShortcutHost();
}

class _ShortcutHost extends State<SdkShortcutHost> {
  final owner = GlobalNodeKey<web.HTMLElement>();
  static final _hosts = <_ShortcutHost>[];
  static final keydown = ((web.KeyboardEvent event) {
    if (event.defaultPrevented || event.isComposing) return;
    final press = shortcutPress(event);
    for (final host in _hosts.toList().reversed) {
      if (host.component.registry.dispatch(
        press,
        apple: appleShortcuts,
        source: InputSource.ofEvent(event),
        available: host.available,
      )) {
        event.preventDefault();
        return;
      }
    }
  }).toJS;

  bool available() {
    final anchors =
        component.anchors?.call() ?? [?owner.currentNode?.parentElement];
    return anchors.any(shortcutAnchorActive);
  }

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) return;
    if (_hosts.isEmpty) web.document.addEventListener('keydown', keydown);
    _hosts.add(this);
  }

  @override
  void dispose() {
    if (kIsWeb && _hosts.remove(this) && _hosts.isEmpty) {
      web.document.removeEventListener('keydown', keydown);
    }
    super.dispose();
  }

  @override
  Component build(BuildContext context) => Component.fragment([
    span(key: owner, attributes: {'hidden': ''}, []),
    ?component.child,
  ]);
}

/// Whether a mounted host can claim this key when it reaches the document.
bool hasPageShortcut(web.KeyboardEvent event) {
  if (event.defaultPrevented) return false;
  final press = shortcutPress(event);
  return _ShortcutHost._hosts.toList().reversed.any(
    (host) =>
        host.component.registry.match(
          press,
          apple: appleShortcuts,
          available: host.available,
        ) !=
        null,
  );
}

bool shortcutAnchorActive(web.Element anchor) {
  final modal =
      web.document.activeElement?.closest(':modal') ??
      web.document.querySelector(':modal');
  return anchor.isConnected &&
      composedClosest(anchor, 'dialog:not([open]),[inert],[hidden]') == null &&
      (modal == null || composedClosest(anchor, ':modal') == modal);
}

bool get appleShortcuts =>
    kIsWeb &&
    RegExp("Mac|iPod|iPad|iPhone").hasMatch(web.window.navigator.platform);
ShortcutPress shortcutPress(web.KeyboardEvent event) {
  final target = event.composedPath().toDart.firstOrNull ?? event.target;
  final editor =
      target != null &&
      target.isA<web.HTMLElement>() &&
      isTypingTarget(target as web.HTMLElement);
  return ShortcutPress(
    event.key,
    code: event.code,
    event: event,
    control: event.ctrlKey,
    meta: event.metaKey,
    shift: event.shiftKey,
    alt: event.altKey,
    repeat: event.repeat,
    inInput: editor,
    composing: event.isComposing,
  );
}

bool isTypingTarget(web.HTMLElement el) {
  if (el.isContentEditable || el.matches('textarea,select')) return true;
  if (!el.isA<web.HTMLInputElement>()) return false;
  return !const {
    'button',
    'checkbox',
    'radio',
    'submit',
    'reset',
    'range',
    'color',
    'file',
    'image',
  }.contains((el as web.HTMLInputElement).type);
}
