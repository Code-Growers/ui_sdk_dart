import 'input_event.dart' show isKeyEvent;

import 'client_render.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

import 'drag_session.dart';
import 'pointer_position.dart';

/// A two-dimensional slider surface with a focusable thumb. The child sets
/// the surface's size. The thumb's logical start and top follow its value.
class SdkArea extends StatefulComponent {
  const SdkArea({
    super.key,
    this.id,
    required this.controller,
    required this.label,
    required this.child,
    required this.thumb,
  });
  final String? id;
  final String label;
  final AreaController controller;
  final Component child, thumb;

  @override
  State<SdkArea> createState() => _AreaState();
}

class _AreaState extends State<SdkArea> {
  final surface = GlobalNodeKey<web.HTMLElement>();
  final thumb = GlobalNodeKey<web.HTMLElement>();
  AreaController get c => component.controller;
  AreaDrag? active;
  late final DomDragSession drag = DomDragSession(
    move: (e) => active?.move(point(e), event: e) ?? false,
    end: (_) {
      final current = active;
      active = null;
      current?.end(event: drag.endEvent);
    },
  );

  bool get rtl =>
      web.window.getComputedStyle(surface.currentNode!).direction == 'rtl';

  AreaValue point(web.PointerEvent e) {
    final rect = surface.currentNode!.getBoundingClientRect();
    return c.pointAt(
      e.viewportX - rect.left,
      e.viewportY - rect.top,
      rect.width,
      rect.height,
      rtl: rtl,
    );
  }

  void down(web.PointerEvent e) {
    if (drag.start(e, () {
      active = c.beginDrag(point(e), event: e);
      return active?.active == true;
    })) {
      e.preventDefault();
      thumb.currentNode?.focus(web.FocusOptions(preventScroll: true));
    }
  }

  void changed() {
    if (c.disabled && kIsWeb) drag.cancel();
    setState(() {});
  }

  void detach() {
    active?.detach();
    active = null;
    if (kIsWeb) drag.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (rendersOnClient(context)) c.addListener(changed);
  }

  @override
  void didUpdateComponent(SdkArea old) {
    super.didUpdateComponent(old);
    if (old.controller != c) {
      old.controller.removeListener(changed);
      detach();
      if (rendersOnClient(context)) c.addListener(changed);
    }
  }

  @override
  void dispose() {
    c.removeListener(changed);
    detach();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final f = c.fractions;
    double percent(double n) => (n * 10000).round() / 100;
    return div(
      key: surface,
      id: component.id,
      attributes: {
        'data-slot': 'area',
        'style': 'position:relative;touch-action:none',
      },
      events: {
        'pointerdown': (e) => down(e as web.PointerEvent),
        // WebKit gives a tap's click to a nearby clickable node unless the
        // surface under the finger listens for clicks.
        'click': (_) {},
      },
      [
        component.child,
        div(
          key: thumb,
          attributes: {
            'data-area-thumb': '',
            'role': 'slider',
            'tabindex': c.disabled ? '-1' : '0',
            'aria-label': component.label,
            'aria-roledescription': '2D slider',
            'aria-valuemin': '${c.x.min}',
            'aria-valuemax': '${c.x.max}',
            'aria-valuenow': '${c.value.x}',
            'aria-valuetext': c.description,
            if (c.disabled) 'aria-disabled': 'true',
            'style':
                'position:absolute;inset-inline-start:${percent(f.x)}%;top:${percent(1 - f.y)}%;--area-x:${f.x};--area-y:${f.y}',
          },
          events: {
            'keydown': (event) {
              // A keydown with no key, like the one autofill sends, isn't a key.
              if (!isKeyEvent(event)) return;
              final e = event as web.KeyboardEvent;
              if (!e.defaultPrevented &&
                  c.key(
                    e.key,
                    rtl: rtl,
                    shift: e.shiftKey,
                    modified: e.altKey || e.ctrlKey || e.metaKey,
                    event: e,
                  )) {
                e.preventDefault();
              }
            },
          },
          [component.thumb],
        ),
      ],
    );
  }
}
