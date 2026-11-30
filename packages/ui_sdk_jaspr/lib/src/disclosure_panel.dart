import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

Future<void> waitForElementMotion(web.HTMLElement element) async {
  final running = element.getAnimations().toDart.where((animation) {
    // An infinite decorative animation must not hold a disclosure open.
    final end = animation.effect?.getComputedTiming().endTime;
    return end == null ||
        !end.isA<JSNumber>() ||
        (end as JSNumber).toDartDouble.isFinite;
  });
  await Future.wait(
    running.map((animation) async {
      try {
        await animation.finished.toDart;
      } catch (_) {
        /* CSS motion was interrupted. */
      }
    }),
  );
}

/// Keeps a closing disclosure mounted until its own CSS motion finishes.
class DisclosurePanel extends StatefulComponent {
  const DisclosurePanel({
    super.key,
    required this.id,
    required this.slot,
    required this.open,
    required this.keepMounted,
    required this.hiddenUntilFound,
    required this.builder,
    this.attributes = const {},
    this.onReveal,
    this.onComplete,
  });
  final String id, slot;
  final bool open, keepMounted, hiddenUntilFound;
  final Component Function() builder;
  final Map<String, String> attributes;
  final void Function()? onReveal;
  final void Function(bool)? onComplete;
  @override
  State<DisclosurePanel> createState() => _PanelState();
}

class _PanelState extends State<DisclosurePanel> {
  final node = GlobalNodeKey<web.HTMLElement>();
  web.ResizeObserver? observer;
  web.HTMLElement? observed;
  bool changing = false;
  int revision = 0;

  @override
  void didUpdateComponent(DisclosurePanel old) {
    super.didUpdateComponent(old);
    if (old.open == component.open || !kIsWeb) return;
    changing = true;
    final current = ++revision;
    context.binding.addPostFrameCallback(() => settle(current));
  }

  Future<void> settle(int current) async {
    if (!mounted || current != revision) return;
    final panel = node.currentNode;
    if (panel != null) {
      await waitForElementMotion(panel);
    }
    if (!mounted || current != revision) return;
    setState(() => changing = false);
    component.onComplete?.call(component.open);
  }

  void observe() {
    if (!mounted) return;
    final panel = node.currentNode;
    if (panel == null) {
      observer?.disconnect();
      observed = null;
      return;
    }
    void measure() {
      if (!mounted || !component.open) return;
      panel.style.setProperty(
        '--${component.slot}-height',
        '${panel.scrollHeight}px',
      );
      panel.style.setProperty(
        '--${component.slot}-width',
        '${panel.scrollWidth}px',
      );
    }

    if (observed != panel) {
      observer?.disconnect();
      observed = panel;
      observer = web.ResizeObserver((() => measure()).toJS)..observe(panel);
    }
    measure();
  }

  @override
  void dispose() {
    observer?.disconnect();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final w = component;
    if (kIsWeb) context.binding.addPostFrameCallback(observe);
    if (!w.open && !changing && !w.keepMounted && !w.hiddenUntilFound)
      return Component.fragment([]);
    return div(
      id: w.id,
      key: node,
      attributes: {
        ...w.attributes,
        'data-slot': w.slot,
        if (w.open) 'data-open': '' else 'data-closed': '',
        if (changing && !w.open) 'data-ending-style': '',
        if (changing && !w.open) 'inert': '',
        if (!w.open && !changing)
          'hidden': w.hiddenUntilFound ? 'until-found' : '',
      },
      events: {
        if (w.hiddenUntilFound) 'beforematch': (_) => w.onReveal?.call(),
      },
      [w.builder()],
    );
  }
}
