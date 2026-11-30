import 'package:jaspr/jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Mirrors native disabled-fieldset inheritance without treating a control's
/// own disabled attribute as inherited state.
mixin FieldsetState<T extends StatefulComponent> on State<T> {
  web.HTMLElement? get fieldsetControl;
  web.MutationObserver? _observer;
  bool fieldsetDisabled = false;

  void _bindFieldsets() {
    if (!mounted) return;
    _observer?.disconnect();
    final control = fieldsetControl;
    if (control == null) return;
    final ancestors = <web.Element>[];
    for (var el = control.parentElement; el != null; el = el.parentElement) {
      if (el.tagName == 'FIELDSET') ancestors.add(el);
    }
    void check() {
      final disabled = ancestors.any(
        (set) =>
            set.hasAttribute('disabled') &&
            set.querySelector(':scope > legend')?.contains(control) != true,
      );
      if (mounted && fieldsetDisabled != disabled)
        setState(() => fieldsetDisabled = disabled);
    }

    if (ancestors.isNotEmpty) {
      final observer = _observer ??= web.MutationObserver(
        (() {
          check();
        }).toJS,
      );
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
