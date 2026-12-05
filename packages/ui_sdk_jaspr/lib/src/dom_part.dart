import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart'
    show FieldOutsideSlot, fieldOutsideAttrs;
import 'package:universal_web/web.dart' as web;

import 'part_styles.dart';

/// Renders a primitive part during SSR and binds its element after mounting.
/// [bind] may return a cleanup for observers, event listeners or measurements.
/// Marks a field part rendered outside any field, so the [SdkDomPart] of
/// that slot writes upstream's plain `data-slot="field-<slot>"`.
class FieldOutsideScope extends InheritedComponent {
  const FieldOutsideScope({required this.slot, required super.child});
  final FieldOutsideSlot slot;

  static FieldOutsideSlot? of(BuildContext context) =>
      context.dependOnInheritedComponentOfExactType<FieldOutsideScope>()?.slot;

  @override
  bool updateShouldNotify(FieldOutsideScope old) => old.slot != slot;
}

class SdkDomPart extends StatefulComponent {
  const SdkDomPart({
    super.key,
    required this.slot,
    required this.tag,
    this.dataSlot,
    this.id,
    this.classes,
    this.attributes = const {},
    this.events = const {},
    this.children = const [],
    this.bind,
  });
  final String slot, tag;

  /// The DOM styling name when it differs from the primitive's logical slot.
  final String? dataSlot;
  final String? id, classes;
  final Map<String, String> attributes;
  final Map<String, EventCallback> events;
  final List<Component> children;
  final void Function()? Function(web.Element element)? bind;

  @override
  State<SdkDomPart> createState() => _DomPartState();
}

class _DomPartState extends State<SdkDomPart> {
  final key = GlobalNodeKey<web.Element>();
  web.Element? bound;
  void Function()? cleanup;
  void detach() {
    bound = null;
    final old = cleanup;
    cleanup = null;
    old?.call();
  }

  void sync() {
    if (!mounted) return;
    final node = key.currentNode;
    if (node == bound) return;
    detach();
    bound = node;
    if (node != null) {
      ensureHiddenPartsStyle(node);
      final slot = component.slot;
      if (slot == 'backdrop' || slot.endsWith('-backdrop'))
        ensureBackdropStyle(node);
      cleanup = component.bind?.call(node);
    }
  }

  @override
  void didUpdateComponent(SdkDomPart old) {
    super.didUpdateComponent(old);
    if (old.bind != component.bind || old.slot != component.slot) detach();
  }

  @override
  void dispose() {
    detach();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    if (kIsWeb) context.binding.addPostFrameCallback(sync);
    return Component.element(
      key: key,
      tag: component.tag,
      id: component.id,
      classes: component.classes,
      attributes: {
        ...component.attributes,
        'data-slot': component.dataSlot ?? component.slot,
        if (FieldOutsideScope.of(context) case final outside?
            when outside.name == component.slot)
          ...fieldOutsideAttrs(outside),
      },
      events: component.events,
      children: component.children,
    );
  }
}
