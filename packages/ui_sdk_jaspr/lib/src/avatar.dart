// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names
import 'client_render.dart';

import 'package:jaspr/jaspr.dart';
import 'package:jaspr/dom.dart';
import 'package:universal_web/web.dart' as web;
import 'package:universal_web/js_interop.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

class SdkAvatar extends StatefulComponent {
  const SdkAvatar({
    super.key,
    required this.id,
    required this.alt,
    required this.fallback,
    this.src,
    this.srcSet,
    this.sizes,
    this.crossOrigin,
    this.referrerPolicy,
    this.loading,
    this.delay = Duration.zero,
    this.onStatus,
  });
  final String id, alt;
  final String? src, srcSet, sizes, crossOrigin, referrerPolicy, loading;
  final Component fallback;
  final Duration delay;
  final void Function(AvatarStatus, AvatarReason)? onStatus;
  @override
  State<SdkAvatar> createState() => _AvatarState();
}

class _AvatarState extends State<SdkAvatar> {
  late final state = AvatarController(
    delay: component.delay,
    onStatus: (s, r) => component.onStatus?.call(s, r),
  );
  int generation = 0;
  bool get hasImage =>
      (component.src ?? '').isNotEmpty || (component.srcSet ?? '').isNotEmpty;
  void refresh() => setState(() {});
  final root = GlobalNodeKey<web.HTMLElement>();
  web.MutationObserver? observer;
  web.HTMLImageElement? observed;
  (String?, String?, String?, String?)? signature;
  late final settled = ((web.Event event) {
    if (event.target == observed) {
      state.settle(generation, loaded: event.type == 'load');
    }
  }).toJS;
  void unlisten() {
    observed?.removeEventListener('load', settled);
    observed?.removeEventListener('error', settled);
  }

  void inspect() {
    if (!mounted) return;
    final image = root.currentNode?.querySelector(
      '[data-slot="avatar-image"]',
    ) as web.HTMLImageElement?;
    final source = image == null
        ? null
        : (
            image.getAttribute('src'),
            image.getAttribute('srcset'),
            image.getAttribute('sizes'),
            image.getAttribute('crossorigin'),
          );
    if (observed == image && signature == source) return;
    unlisten();
    observed = image;
    signature = source;
    image?.addEventListener('load', settled);
    image?.addEventListener('error', settled);
    final hasSource =
        (source?.$1 ?? '').isNotEmpty || (source?.$2 ?? '').isNotEmpty;
    generation = state.sourceChanged(
      hasImage: image != null,
      loaded: image == null
          ? null
          : !hasSource
          ? false
          : image.complete
          ? image.naturalWidth > 0
          : null,
    );
  }

  void bind() {
    if (!mounted || root.currentNode == null) return;
    observer =
        web.MutationObserver(
          (() {
            inspect();
          }).toJS,
        )..observe(
          root.currentNode!,
          web.MutationObserverInit(
            subtree: true,
            childList: true,
            attributes: true,
            attributeFilter: [
              'src',
              'srcset',
              'sizes',
              'crossorigin',
            ].map((s) => s.toJS).toList().toJS,
          ),
        );
    inspect();
  }

  @override
  void initState() {
    super.initState();
    if (rendersOnClient(context)) state.addListener(refresh);
    if (kIsWeb) {
      state.mount();
      context.binding.addPostFrameCallback(bind);
    }
  }

  @override
  void didUpdateComponent(SdkAvatar old) {
    super.didUpdateComponent(old);
    if (old.src != component.src ||
        old.srcSet != component.srcSet ||
        old.sizes != component.sizes ||
        old.crossOrigin != component.crossOrigin) {
      signature = null;
    }
    state.setDelay(component.delay);
  }

  @override
  void dispose() {
    observer?.disconnect();
    unlisten();
    state.removeListener(refresh);
    state.dispose();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final source =
        signature ??
        (
          component.src,
          component.srcSet,
          component.sizes,
          component.crossOrigin,
        );
    final loaded = state.status == AvatarStatus.loaded;
    return span(
      key: root,
      id: component.id,
      attributes: {
        'data-slot': 'avatar-root',
        'data-loading-status': state.status.name,
      },
      [
        if (hasImage)
          Component.element(
            tag: 'img',
            id: '${component.id}-image',
            attributes: {
              'data-slot': 'avatar-image',
              'data-loading-status': state.status.name,
              if (source.$1 case final src? when src.isNotEmpty) 'src': src,
              'alt': component.alt,
              if (source.$2 case final s?) 'srcset': s,
              if (source.$3 case final s?) 'sizes': s,
              if (source.$4 case final s?) 'crossorigin': s,
              if (component.referrerPolicy case final s?) 'referrerpolicy': s,
              if (component.loading case final s?) 'loading': s,
              if (!loaded) 'aria-hidden': 'true',
              if (!loaded) 'style': 'position:absolute;width:1px;height:1px;opacity:0;pointer-events:none',
            },
          ),
        if (state.showFallback)
          span(
            attributes: {
              'data-slot': 'avatar-fallback',
              'data-loading-status': state.status.name,
            },
            [component.fallback],
          ),
      ],
    );
  }
}
