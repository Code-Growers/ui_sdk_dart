import 'package:jaspr/dom.dart' as dom;
import 'package:jaspr/jaspr.dart';
import 'package:universal_web/web.dart' as web;
import 'package:universal_web/js_interop.dart';

const _controls =
    '[data-slot="checkbox-group"],[data-slot="color-picker-root"],[data-slot="date-input-root"],[role="radiogroup"],[role="checkbox"],[role="switch"],[role="radio"],[role="combobox"],[role="slider"],[role="spinbutton"],[role="textbox"],[role="listbox"],[data-slot="file-input-trigger"],input:not([type="hidden"]):not([aria-hidden="true"]),select:not([aria-hidden="true"]),textarea:not([aria-hidden="true"]),button:not([data-slot="toggle"])';
const _toggles = '[data-slot="toggle-group"],[data-slot="toggle"]';
const _interactive = 'a[href],button,input,select,textarea';
final _trees = <web.Node, _LabelTree>{};
int _serial = 0;

class _LabelTree {
  _LabelTree(this.root) {
    observer =
        web.MutationObserver(
          (() {
            refresh();
          }).toJS,
        )..observe(
          root,
          web.MutationObserverInit(
            childList: true,
            subtree: true,
            attributes: true,
            attributeFilter: [
              'for',
              'id',
              'role',
              'type',
              'aria-hidden',
              'aria-label',
              'aria-labelledby',
              'data-slot',
            ].map((s) => s.toJS).toList().toJS,
          ),
        );
  }
  final web.Node root;
  final labels = <_Label>{};
  final written = <web.HTMLElement, String>{};
  late final web.MutationObserver observer;
  void refresh() {
    final grouped = <web.HTMLElement, List<web.HTMLLabelElement>>{};
    for (final label in labels) {
      final element = label.node.currentNode;
      if (element == null || !element.isConnected) continue;
      final target = label.customTarget();
      if (target == null) continue;
      if (element.id.isEmpty) {
        String id;
        do {
          id = 'ui-sdk-label-${++_serial}';
        } while (label.byId(id) != null);
        element.id = id;
      }
      (grouped[target] ??= []).add(element);
    }
    for (final control in {...written.keys, ...grouped.keys}) {
      final current = control.getAttribute('aria-labelledby'),
          ours = written[control];
      if (current != null && current != ours) {
        written.remove(control);
        continue;
      }
      final owned = grouped[control] ?? [];
      owned.sort(
        (a, b) => a == b
            ? 0
            : (a.compareDocumentPosition(b) & 4) != 0
            ? -1
            : 1,
      );
      final ids = control.getAttribute('aria-label')?.trim().isNotEmpty == true
          ? ''
          : owned.map((l) => l.id).join(' ');
      if (ids.isEmpty) {
        if (ours != null && current == ours) {
          control.removeAttribute('aria-labelledby');
        }
        written.remove(control);
      } else {
        written[control] = ids;
        if (current != ids) control.setAttribute('aria-labelledby', ids);
      }
    }
  }

  void remove(_Label label) {
    labels.remove(label);
    refresh();
    if (labels.isEmpty) {
      observer.disconnect();
      _trees.remove(root);
    }
  }
}

class SdkLabel extends StatefulComponent {
  const SdkLabel({super.key, this.controlId, required this.child, this.id});
  final String? controlId, id;
  final Component child;
  @override
  State<SdkLabel> createState() => _Label();
}

class _Label extends State<SdkLabel> {
  final node = GlobalNodeKey<web.HTMLLabelElement>();
  _LabelTree? tree;
  web.Element? byId(String id) {
    final root = node.currentNode?.getRootNode();
    if (root == null) return null;
    if (root.nodeType == 9) return (root as web.Document).getElementById(id);
    if (root.nodeType == 11) return (root as web.ShadowRoot).getElementById(id);
    return null;
  }

  web.HTMLElement? customTarget() {
    final label = node.currentNode;
    if (label == null) return null;
    final ref = label.getAttribute('for');
    final root = ref == null
        ? (label.control == null ? label : null)
        : byId(ref);
    if (root == null) return null;
    final isSliderGroup =
        root.getAttribute('data-slot') == 'slider-root' &&
        root.querySelectorAll('input[type=range]').length > 1;
    final target = root.hasAttribute('data-suggestions')
        ? root.querySelector('[data-field-control]')
        : isSliderGroup || root.matches(_controls)
        ? root
        : root.querySelector(_controls) ??
              (root.matches(_toggles) ? root : root.querySelector(_toggles));
    if (target == null || target == label.control && target == root) {
      return null;
    }
    return target as web.HTMLElement;
  }

  void bind() {
    if (!mounted || !kIsWeb) return;
    final root = node.currentNode?.getRootNode();
    if (root == null) return;
    if (tree?.root != root) {
      tree?.remove(this);
      tree = _trees.putIfAbsent(root, () => _LabelTree(root));
      tree!.labels.add(this);
    }
    tree!.refresh();
  }

  @override
  void initState() {
    super.initState();
    if (kIsWeb) context.binding.addPostFrameCallback(bind);
  }

  @override
  void didUpdateComponent(SdkLabel old) {
    super.didUpdateComponent(old);
    if (kIsWeb) context.binding.addPostFrameCallback(bind);
  }

  @override
  void dispose() {
    tree?.remove(this);
    super.dispose();
  }

  bool inside(web.Event e, web.HTMLElement? control) {
    final target = e.target as web.Element, el = node.currentNode!;
    if (control != null && control.contains(target) && !control.contains(el)) {
      return true;
    }
    final other = target.closest(_interactive);
    return other != null && other != el && el.contains(other);
  }

  void press(web.Event e) {
    final el = node.currentNode;
    if (el == null) return;
    final native = el.control;
    final target =
        customTarget() ??
        (native != null &&
                native.tabIndex < 0 &&
                !native.hasAttribute('tabindex')
            ? native
            : null);
    if (target == null ||
        inside(e, target) ||
        target.matches(':disabled,[aria-disabled="true"]')) {
      return;
    }
    if (target.matches(
      '[role="checkbox"],[role="switch"],[role="radio"],input[type="checkbox"],input[type="radio"]',
    )) {
      target.focus();
      target.click();
    } else if (target.matches('[data-field-control]')) {
      target.focus();
    } else if (target.matches('[role="radiogroup"]') ||
        target.matches('button:not([role]),[role="button"]') &&
            !target.hasAttribute('aria-expanded')) {
      target.click();
    } else if (target.matches(
      '[role="group"],[data-slot="color-picker-root"]',
    )) {
      (target.querySelector(
        'input:not([type=hidden]),[tabindex="0"]',
      ) as web.HTMLElement?)?.focus();
    } else {
      target.focus();
    }
    e.preventDefault();
  }

  @override
  Component build(BuildContext context) => dom.label(
    key: node,
    id: component.id,
    attributes: {
      'data-slot': 'label',
      if (component.controlId case final id?) 'for': id,
    },
    events: {
      'click': press,
      'mousedown': (event) {
        final e = event as web.MouseEvent;
        if (e.detail > 1 && !inside(e, customTarget())) e.preventDefault();
      },
    },
    [component.child],
  );
}
