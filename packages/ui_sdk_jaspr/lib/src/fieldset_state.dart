import 'dom_tree.dart' show elementInTree;

import 'package:jaspr/jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

Iterable<web.Element> ancestorFieldsets(web.Element control) sync* {
  for (var el = control.parentElement; el != null; el = el.parentElement) {
    if (el.tagName == 'FIELDSET') yield el;
  }
}

bool disabledByFieldset(web.Element control, Iterable<web.Element> fieldsets) =>
    fieldsets.any(
      (set) =>
          set.hasAttribute('disabled') &&
          set.querySelector(':scope > legend')?.contains(control) != true,
    );

/// Whether a disabled fieldset around [root] takes the native controls in it
/// from a person. Links and authored elements keep working there, so a
/// component made of those alone says itself what it does.
bool lockedByFieldset(web.Element root) {
  const native = 'button, input, select, textarea';
  return disabledByFieldset(root, ancestorFieldsets(root)) &&
      (root.matches(native) || root.querySelector(native) != null);
}

/// Mirrors native disabled-fieldset inheritance without treating a control's
/// own disabled attribute as inherited state.
mixin FieldsetState<T extends StatefulComponent> on State<T> {
  web.HTMLElement? get fieldsetControl;
  web.MutationObserver? _observer;
  bool fieldsetDisabled = false;

  void onFieldsetDisabledChanged(bool disabled) {}

  bool get useLegendName => false;
  String? _writtenLegend;
  static int _legendSequence = 0;

  final _renderedNames = <String, String?>{};

  /// The name attributes to render on [fieldsetControl]. Jaspr removes what a
  /// build leaves out, so a name the page set itself, or the legends', stays
  /// only while each build renders it again.
  Map<String, String> nameAttributes({String? label, String? labelledBy}) {
    final control = kIsWeb ? fieldsetControl : null;
    final names = <String, String>{};
    for (final (name, own) in [
      ('aria-label', label),
      ('aria-labelledby', labelledBy),
    ]) {
      final shown = control?.getAttribute(name);
      final value = own ?? (shown == _renderedNames[name] ? null : shown);
      _renderedNames[name] = own;
      if (value != null) names[name] = value;
    }
    return names;
  }

  void refreshLegendName() {
    final control = fieldsetControl;
    if (control == null || !useLegendName) {
      _writtenLegend = null;
      return;
    }
    final current = control.getAttribute('aria-labelledby');
    if (current != null && current != _writtenLegend) return;

    final ids = <String>[];
    if (!control.hasAttribute('aria-label')) {
      const sets = 'fieldset, [data-slot="field-set"]';
      final set = control.parentElement?.closest(sets);
      final legends = set?.querySelectorAll(
        ':scope > legend, [data-slot="field-legend"]',
      );
      if (legends != null) {
        for (var i = 0; i < legends.length; i++) {
          final legend = legends.item(i) as web.Element;
          if (legend.closest(sets) != set || legend.contains(control)) continue;
          if (legend.id.isEmpty) {
            String id;
            do {
              id = 'ui-sdk-legend-${++_legendSequence}';
            } while (elementInTree(legend, id) != null);
            legend.id = id;
          }
          ids.add(legend.id);
        }
      }
    }
    final name = ids.isEmpty ? null : ids.join(' ');
    if (name != current) {
      if (name == null) {
        control.removeAttribute('aria-labelledby');
      } else {
        control.setAttribute('aria-labelledby', name);
      }
    }
    _writtenLegend = name;
  }

  // Each parent watches its direct child on the path to the control. Moving
  // a wrapper changes fieldset inheritance without changing the control.
  final _path = <web.Node, web.Node>{};
  final _fieldsets = <web.Element>{};
  bool _waitingForMount = false;

  void _changed(JSArray<web.MutationRecord> records) {
    if (!mounted) return;
    if (_waitingForMount && fieldsetControl?.isConnected == true) {
      _bindFieldsets();
      return;
    }
    for (final record in records.toDart) {
      if (record.type == 'attributes' || _fieldsets.contains(record.target)) {
        _bindFieldsets();
        return;
      }
      final child = _path[record.target];
      if (child == null) continue;
      for (var i = 0; i < record.removedNodes.length; i++) {
        if (record.removedNodes.item(i) == child) {
          _bindFieldsets();
          return;
        }
      }
    }
  }

  void _bindFieldsets() {
    if (!mounted) return;
    _observer?.disconnect();
    _path.clear();
    _fieldsets.clear();
    final control = fieldsetControl;
    if (control == null) return;
    refreshLegendName();
    _fieldsets.addAll(ancestorFieldsets(control));
    final observer = _observer ??= web.MutationObserver(_changed.toJS);
    _waitingForMount = !control.isConnected;
    if (_waitingForMount) {
      final doc = control.ownerDocument;
      if (doc != null) {
        observer.observe(
          doc,
          web.MutationObserverInit(childList: true, subtree: true),
        );
      }
    }
    final moves = web.MutationObserverInit(childList: true);
    final fieldsetChanges = web.MutationObserverInit(
      childList: true,
      attributeFilter: ['disabled'.toJS].toJS,
    );
    for (web.Node child = control; child.parentNode != null;) {
      final parent = child.parentNode!;
      _path[parent] = child;
      observer.observe(
        parent,
        _fieldsets.contains(parent) ? fieldsetChanges : moves,
      );
      child = parent;
    }
    if (useLegendName) {
      observer.observe(
        control,
        web.MutationObserverInit(
          attributeFilter: ['aria-label'.toJS, 'aria-labelledby'.toJS].toJS,
        ),
      );
    }
    final disabled = disabledByFieldset(control, _fieldsets);
    if (fieldsetDisabled != disabled) {
      setState(() => fieldsetDisabled = disabled);
      onFieldsetDisabledChanged(disabled);
    }
  }

  @override
  void initState() {
    super.initState();
    if (kIsWeb) context.binding.addPostFrameCallback(_bindFieldsets);
  }

  @override
  void didUpdateComponent(T oldComponent) {
    super.didUpdateComponent(oldComponent);
    if (kIsWeb) context.binding.addPostFrameCallback(_bindFieldsets);
  }

  @override
  void dispose() {
    _observer?.disconnect();
    super.dispose();
  }
}
