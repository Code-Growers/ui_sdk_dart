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

/// The shortcuts of a page, wherever focus is. They share the sequences typed.
class _PageShortcuts {
  _PageShortcuts({
    required this.registry,
    required this.available,
    required this.documents,
  });
  final SdkShortcutRegistry Function() registry;
  final bool Function(web.Document) available;
  final Iterable<web.Document> Function() documents;

  static final _sources = <_PageShortcuts>[];
  static final _listening = <web.Document>{};
  static final _dispatcher = ShortcutDispatcher();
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
    final press = shortcutPress(event);
    if (event.defaultPrevented ||
        event.isComposing ||
        _activatesControl(event)) {
      _dispatcher.interrupt(press);
      return;
    }
    if (_dispatcher.dispatch(
      press,
      candidates(event),
      apple: appleShortcuts,
      source: InputSource.ofEvent(event),
    )) {
      event.preventDefault();
    }
  }

  // The newest first, so it wins.
  static List<ShortcutCandidate> candidates(web.KeyboardEvent event) {
    final document = eventDocument(event);
    return [
      for (final source in _sources.reversed)
        (
          registry: source.registry(),
          available: () =>
              _sources.contains(source) && source.available(document),
        ),
    ];
  }

  static web.Document eventDocument(web.KeyboardEvent event) {
    final target = event.composedPath().toDart.firstOrNull ?? event.target;
    if (target == null) return web.document;
    final node = _ShortcutTarget(target as JSObject);
    if (node.nodeType == 9) return target as web.Document;
    return node.ownerDocument ?? web.document;
  }

  void add() => _sources.add(this);

  void remove() {
    if (_sources.remove(this)) sync();
  }

  static void sync() {
    final next = {for (final source in _sources) ...source.documents()};
    for (final document in _listening.difference(next)) {
      document.removeEventListener('keydown', keydown);
      document.defaultView?.removeEventListener('keydown', escape);
      _listening.remove(document);
    }
    for (final document in next.difference(_listening)) {
      document.addEventListener('keydown', keydown);
      document.defaultView?.addEventListener('keydown', escape);
      _listening.add(document);
    }
  }
}

/// Runs [handler] for [keys] pressed anywhere on the page while [available]
/// allows it, like a trigger's own shortcut. Returns an unregister callback.
void Function() registerPageShortcut(
  String keys,
  void Function() handler, {
  required bool Function() available,
}) {
  final registry = SdkShortcutRegistry()
    ..register(ShortcutBinding(keys, handler));
  final source = _PageShortcuts(
    registry: () => registry,
    available: (document) => document == web.document && available(),
    documents: () => [web.document],
  )..add();
  _PageShortcuts.sync();
  return source.remove;
}

class _ShortcutHost extends State<SdkShortcutHost> {
  final owner = GlobalNodeKey<web.HTMLElement>();
  late final shortcuts = _PageShortcuts(
    registry: () => component.registry,
    available: available,
    documents: () => [for (final anchor in anchors) ?anchor.ownerDocument],
  );

  Iterable<web.Element> get anchors =>
      component.anchors?.call() ?? [?owner.currentNode?.parentElement];

  bool available(web.Document document) => anchors.any(
    (anchor) =>
        anchor.ownerDocument == document && shortcutAnchorActive(anchor),
  );

  @override
  void initState() {
    super.initState();
    if (kIsWeb) shortcuts.add();
  }

  @override
  void dispose() {
    if (kIsWeb) shortcuts.remove();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    if (kIsWeb) {
      context.binding.addPostFrameCallback(() {
        if (mounted) _PageShortcuts.sync();
      });
    }
    return Component.fragment([
      span(key: owner, attributes: {'hidden': ''}, []),
      ?component.child,
    ]);
  }
}

// DOM objects from another document may have a different JS constructor.
extension type _ShortcutTarget(JSObject _) implements JSObject {
  external int? get nodeType;
  external web.Document? get ownerDocument;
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

bool _activatesControl(web.KeyboardEvent event) {
  if (event.ctrlKey ||
      event.altKey ||
      event.metaKey ||
      (event.key != 'Enter' && event.key != ' ')) {
    return false;
  }
  final target = event.composedPath().toDart.firstOrNull ?? event.target;
  if (target == null || _ShortcutTarget(target as JSObject).nodeType != 1) {
    return false;
  }
  final el = target as web.Element;
  return el.matches(
        'button,summary,input:is([type=button],[type=submit],[type=reset],[type=image],[type=file],[type=color])',
      ) ||
      (event.key == 'Enter'
          ? el.matches('a[href],area[href]')
          : el.matches('input[type=checkbox],input[type=radio]'));
}

/// Whether a mounted host can claim this key when it reaches the document.
bool hasPageShortcut(web.KeyboardEvent event) {
  if (event.defaultPrevented || _activatesControl(event)) return false;
  return _PageShortcuts._dispatcher.claims(
    shortcutPress(event),
    _PageShortcuts.candidates(event),
    apple: appleShortcuts,
  );
}

bool shortcutAnchorActive(web.Element anchor) {
  final document = anchor.ownerDocument;
  final modal =
      document?.activeElement?.closest(':modal') ??
      document?.querySelector(':modal');
  return anchor.isConnected &&
      composedClosest(anchor, 'dialog:not([open]),[inert],[hidden]') == null &&
      (modal == null || composedClosest(anchor, ':modal') == modal);
}

/// The `aria-keyshortcuts` attribute of a control with the shortcut [keys].
/// Keys that are only sequences, like `g then i`, have none.
Map<String, String> ariaShortcutAttributes(String? keys) {
  final value = ariaKeyshortcuts(keys ?? '', apple: appleShortcuts);
  return {if (value.isNotEmpty) 'aria-keyshortcuts': value};
}

bool get appleShortcuts => isApple();
ShortcutPress shortcutPress(web.KeyboardEvent event) {
  final target = event.composedPath().toDart.firstOrNull ?? event.target;
  final editor =
      target != null &&
      _ShortcutTarget(target as JSObject).nodeType == 1 &&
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
  if (el.localName != 'input') return false;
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
