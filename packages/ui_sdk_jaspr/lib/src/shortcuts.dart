import 'input_event.dart' show isKeyEvent;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'dom_tree.dart';
import 'env.dart' show isApple;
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
  // Escape goes to an open layer first, even one that listened after a page
  // shortcut: page shortcuts hear it only once it reaches the window.
  static final keydown = ((web.KeyboardEvent event) {
    if (!isKeyEvent(event)) return;
    if (event.key != 'Escape') dispatch(event);
  }).toJS;
  static final escape = ((web.KeyboardEvent event) {
    if (!isKeyEvent(event)) return;
    if (event.key == 'Escape') dispatch(event);
  }).toJS;
  static void dispatch(web.KeyboardEvent event) {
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
  }

  bool available() {
    final anchors =
        component.anchors?.call() ?? [?owner.currentNode?.parentElement];
    return anchors.any(shortcutAnchorActive);
  }

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) return;
    if (_hosts.isEmpty) {
      web.document.addEventListener('keydown', keydown);
      web.window.addEventListener('keydown', escape);
    }
    _hosts.add(this);
  }

  @override
  void dispose() {
    if (kIsWeb && _hosts.remove(this) && _hosts.isEmpty) {
      web.document.removeEventListener('keydown', keydown);
      web.window.removeEventListener('keydown', escape);
    }
    super.dispose();
  }

  @override
  Component build(BuildContext context) => Component.fragment([
    span(key: owner, attributes: {'hidden': ''}, []),
    ?component.child,
  ]);
}

/// A Shortcut part: the keys of [keys] as people read them, like `⌘K` on
/// Apple platforms and `Ctrl+K` elsewhere. Place it anywhere, such as in a
/// dialog or drawer opened only through its controller. A server renders the
/// neutral names, and the client shows its own platform's once it renders.
/// Screen readers skip it; give the control `aria-keyshortcuts` instead.
///
/// Without [keys] it shows the shortcut it inherits from the nearest
/// [SdkShortcutScope], like the one a dialog or popover trigger gives its
/// content; its own [keys] win over the inherited ones. A [child] is the
/// author's own content, which it shows in place of the keys.
class SdkShortcutKeys extends StatelessComponent {
  const SdkShortcutKeys(
    this.keys, {
    super.key,
    this.slot = 'shortcut',
    this.child,
  });

  /// A part that shows the shortcut it inherits.
  const SdkShortcutKeys.inherited({super.key, this.slot = 'shortcut'})
    : keys = null,
      child = null;
  final String? keys;
  final String slot;
  final Component? child;

  @override
  Component build(BuildContext context) {
    final keys = this.keys ?? SdkShortcutScope.of(context) ?? '';
    return span(
      attributes: {'data-slot': slot, 'aria-hidden': 'true'},
      [
        if (child case final own?)
          own
        else if (keys.isNotEmpty)
          .text(formatShortcut(keys, apple: appleShortcuts)),
      ],
    );
  }
}

/// Gives the [SdkShortcutKeys] parts under it a shortcut to inherit.
class SdkShortcutScope extends InheritedComponent {
  const SdkShortcutScope({super.key, required this.keys, required super.child});
  final String? keys;

  static String? of(BuildContext context) =>
      context.dependOnInheritedComponentOfExactType<SdkShortcutScope>()?.keys;

  @override
  bool updateShouldNotify(SdkShortcutScope old) => keys != old.keys;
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

bool get appleShortcuts => isApple();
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
