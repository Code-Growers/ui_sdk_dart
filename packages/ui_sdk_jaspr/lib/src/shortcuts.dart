import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

class SdkShortcutHost extends StatefulComponent {
  const SdkShortcutHost({
    super.key,
    required this.registry,
    required this.child,
  });
  final SdkShortcutRegistry registry;
  final Component child;
  @override
  State<SdkShortcutHost> createState() => _ShortcutHost();
}

class _ShortcutHost extends State<SdkShortcutHost> {
  final owner = GlobalNodeKey<web.HTMLElement>();
  late final keydown = ((web.KeyboardEvent event) {
    if (event.defaultPrevented || event.isComposing) return;
    if (owner.currentNode?.parentElement?.closest(
          'dialog:not([open]),[inert],[hidden]',
        ) !=
        null)
      return;
    final modal =
        web.document.activeElement?.closest(':modal') ??
        web.document.querySelector(':modal');
    if (modal != null && !modal.contains(owner.currentNode)) return;
    if (component.registry.dispatch(
      shortcutPress(event),
      apple: appleShortcuts,
    )) {
      event.preventDefault();
    }
  }).toJS;
  @override
  void initState() {
    super.initState();
    if (kIsWeb) web.document.addEventListener('keydown', keydown);
  }

  @override
  void dispose() {
    if (kIsWeb) web.document.removeEventListener('keydown', keydown);
    super.dispose();
  }

  @override
  Component build(BuildContext context) => Component.fragment([
    span(key: owner, attributes: {'hidden': ''}, []),
    component.child,
  ]);
}

bool get appleShortcuts =>
    kIsWeb &&
    RegExp("Mac|iPod|iPad|iPhone").hasMatch(web.window.navigator.platform);
ShortcutPress shortcutPress(web.KeyboardEvent event) {
  final target = event.target;
  final editor =
      target != null &&
      target.isA<web.Element>() &&
      (target as web.Element).closest(
            'input,textarea,select,[contenteditable]:not([contenteditable="false"])',
          ) !=
          null;
  return ShortcutPress(
    event.key,
    code: event.code,
    control: event.ctrlKey,
    meta: event.metaKey,
    shift: event.shiftKey,
    alt: event.altKey,
    repeat: event.repeat,
    inInput: editor,
    composing: event.isComposing,
  );
}
