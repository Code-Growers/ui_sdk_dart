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

  void _bindFieldsets() {
    if (!mounted) return;
    _observer?.disconnect();
    final control = fieldsetControl;
    if (control == null) return;
    refreshLegendName();
    final ancestors = ancestorFieldsets(control).toList();
    void check() {
      final disabled = disabledByFieldset(control, ancestors);
      if (mounted && fieldsetDisabled != disabled) {
        setState(() => fieldsetDisabled = disabled);
        onFieldsetDisabledChanged(disabled);
      }
    }

    if (ancestors.isNotEmpty || useLegendName) {
      final observer = _observer ??= web.MutationObserver(
        (() {
          refreshLegendName();
          check();
        }).toJS,
      );
      if (useLegendName) {
        observer.observe(
          control,
          web.MutationObserverInit(
            attributes: true,
            attributeFilter: ['aria-label'.toJS, 'aria-labelledby'.toJS].toJS,
          ),
        );
      }
      for (final set in ancestors) {
        observer.observe(
          set,
          web.MutationObserverInit(
            attributes: true,
            attributeFilter: ['disabled'.toJS].toJS,
            childList: true,
          ),
        );
      }
    }
    check();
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
