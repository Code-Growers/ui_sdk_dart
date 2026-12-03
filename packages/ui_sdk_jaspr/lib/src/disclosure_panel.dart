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
    this.focusTrigger,
    this.onComplete,
  });
  final String id, slot;
  final bool open, keepMounted, hiddenUntilFound;
  final Component Function() builder;
  final Map<String, String> attributes;
  final void Function()? onReveal, focusTrigger;
  final void Function(bool)? onComplete;
  @override
  State<DisclosurePanel> createState() => _PanelState();
}

class _PanelState extends State<DisclosurePanel> {
  final node = GlobalNodeKey<web.HTMLElement>();
  web.ResizeObserver? observer;
  web.MutationObserver? hiddenObserver;
  web.HTMLElement? observed;
  bool changing = false;
  int revision = 0;
  ({String height, String width})? exitSize;
  ({int height, int width})? previousContent;

  void writeSize(web.HTMLElement panel, String height, String width) {
    panel.style.setProperty('--${component.slot}-height', height);
    panel.style.setProperty('--${component.slot}-width', width);
  }

  @override
  void didUpdateComponent(DisclosurePanel old) {
    super.didUpdateComponent(old);
    if (old.open == component.open || !kIsWeb) return;
    final panel = node.currentNode;
    exitSize = null;
    previousContent = null;
    if (!component.open && panel != null) {
      if (panel.matches(':focus-within') ||
          panel.contains(panel.ownerDocument?.activeElement)) {
        component.focusTrigger?.call();
      }
      final style = web.window.getComputedStyle(panel);
      exitSize = (height: style.height, width: style.width);
      previousContent = (height: panel.scrollHeight, width: panel.scrollWidth);
    }
    changing = true;
    final current = ++revision;
    context.binding.addPostFrameCallback(() => settle(current));
  }

  Future<void> settle(int current) async {
    if (!mounted || current != revision) return;
    final panel = node.currentNode;
    if (panel != null) {
      // Children have reconciled. Keep an interrupted opening's visible size
      // unless this same update changed the content along that axis.
      if (exitSize case final size? when !component.open) {
        final height = panel.scrollHeight, width = panel.scrollWidth;
        exitSize = (
          height: height == previousContent?.height
              ? size.height
              : '${height}px',
          width: width == previousContent?.width ? size.width : '${width}px',
        );
        writeSize(panel, exitSize!.height, exitSize!.width);
      }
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
      hiddenObserver?.disconnect();
      observed = null;
      return;
    }
    void measure() {
      if (!mounted || !component.open) return;
      writeSize(panel, '${panel.scrollHeight}px', '${panel.scrollWidth}px');
    }

    void restoreHiddenState() {
      if (!mounted || component.open || changing) return;
      final hidden = panel.getAttribute('hidden');
      if (component.hiddenUntilFound && hidden != 'until-found') {
        // The browser removes hidden after a match, even if opening was vetoed.
        panel.setAttribute('hidden', 'until-found');
      } else if (!component.hiddenUntilFound && hidden == 'until-found') {
        panel.setAttribute('hidden', '');
      }
    }

    if (observed != panel) {
      observer?.disconnect();
      hiddenObserver?.disconnect();
      observed = panel;
      hiddenObserver = web.MutationObserver(restoreHiddenState.toJS)
        ..observe(
          panel,
          web.MutationObserverInit(
            attributes: true,
            attributeFilter: ['hidden'.toJS].toJS,
          ),
        );
      observer = web.ResizeObserver((() => measure()).toJS)..observe(panel);
    }
    restoreHiddenState();
    measure();
  }

  @override
  void dispose() {
    observer?.disconnect();
    hiddenObserver?.disconnect();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final w = component;
    if (kIsWeb) context.binding.addPostFrameCallback(observe);
    if (!w.open && !changing && !w.keepMounted && !w.hiddenUntilFound)
      return Component.fragment([]);
    final size = changing ? exitSize : (height: '0px', width: '0px');
    return div(
      id: w.id,
      key: node,
      attributes: {
        ...w.attributes,
        if (!w.open && size != null)
          'style':
              "${w.attributes['style'] ?? ''};--${w.slot}-height:${size.height};--${w.slot}-width:${size.width}",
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
