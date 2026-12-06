import 'input_event.dart' show isKeyEvent;
import 'client_render.dart';
import 'pointer_position.dart';
import 'primitive.dart' show SdkObservationScope;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

class SdkResizable extends StatefulComponent {
  const SdkResizable({
    super.key,
    required this.id,
    required this.controller,
    required this.panelBuilder,
    this.label,
    this.handleLabel,
    this.handleId,
    this.handleSize = 8,
  });
  final String id;
  final ResizableController controller;
  final Component Function(ResizablePanel) panelBuilder;
  final String? label;
  final String Function(int index)? handleLabel, handleId;
  final double handleSize;
  @override
  State<SdkResizable> createState() => _ResizableState();
}

/// Saves layouts in the page's local storage.
final browserResizableStorage = ResizableStorage(
  (key) => web.window.localStorage.getItem(key),
  (key, value) => web.window.localStorage.setItem(key, value),
);

class _ResizableState extends State<SdkResizable> {
  final observation = ValueObservationBinding<List<double>>();
  ResizableController get c => component.controller;
  web.ResizeObserver? observer;
  int? pointer;
  double origin = 0;
  web.Element? get root => web.document.getElementById(component.id);
  String panelId(int i) =>
      '${component.id}-panel-${Uri.encodeComponent(c.panels[i].id)}';
  late final storageChanged = ((web.StorageEvent event) {
    if (c.autoSaveId != null &&
        c.usesStorage(browserResizableStorage) &&
        event.key == resizableStorageKey(c.autoSaveId!) &&
        event.storageArea == web.window.localStorage) {
      c.refreshSavedLayout();
    }
  }).toJS;
  void update() {
    if (c.dragging == null) setPageStyle(null);
    setState(() {});
  }

  /// The page-wide drag styles, like upstream's adopted sheet: the handle's
  /// cursor everywhere, no text selection and no iframe taking the moves
  /// while a mouse or pen drag runs. A touch drag writes none, as it shows
  /// no cursor and its pointer is captured. Null removes them.
  static web.HTMLStyleElement? _pageStyle;
  bool _styled = false;
  void setPageStyle(String? cursor) {
    if (!kIsWeb || (cursor == null && !_styled)) return;
    _styled = cursor != null;
    if (cursor == null) {
      _pageStyle?.remove();
      _pageStyle = null;
      return;
    }
    final style = _pageStyle ??=
        (web.document.createElement('style') as web.HTMLStyleElement)
          ..setAttribute('data-ui-sdk', 'resizable');
    style.textContent =
        '*,*::before,*::after{cursor:$cursor!important;user-select:none!important;-webkit-user-select:none!important}iframe{pointer-events:none!important}';
    if (!style.isConnected) web.document.head!.append(style);
  }

  void measure() {
    final r = root;
    if (r == null) return;
    final rect = r.getBoundingClientRect(),
        space =
            (c.vertical ? rect.height : rect.width) -
            component.handleSize * (c.panels.length - 1);
    final font = web.window
        .getComputedStyle(web.document.documentElement!)
        .fontSize
        .replaceAll('px', '');
    c.measure(space, rem: double.tryParse(font) ?? 16);
  }

  void observe() {
    if (!mounted || !kIsWeb) return;
    observer?.disconnect();
    if (root case final el?) {
      observer = web.ResizeObserver(
        (() {
          if (mounted) measure();
        }).toJS,
      )..observe(el);
      measure();
      if (c.autoSaveId != null && !c.hasStorage) {
        c.bindStorage(browserResizableStorage);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    if (rendersOnClient(context)) c.addListener(update);
    if (kIsWeb) web.window.addEventListener('storage', storageChanged);
    if (kIsWeb) context.binding.addPostFrameCallback(observe);
  }

  @override
  void didUpdateComponent(SdkResizable old) {
    super.didUpdateComponent(old);
    if (old.controller != c) {
      old.controller.removeListener(update);
      old.controller.end();
      pointer = null;
      setPageStyle(null);
      if (rendersOnClient(context)) c.addListener(update);
    }
    if (kIsWeb) context.binding.addPostFrameCallback(observe);
  }

  @override
  void dispose() {
    observation.dispose();
    observer?.disconnect();
    if (kIsWeb) web.window.removeEventListener('storage', storageChanged);
    c.removeListener(update);
    c.end();
    setPageStyle(null);
    super.dispose();
  }

  void release(web.Event event) {
    if (pointer != (event as web.PointerEvent).pointerId) return;
    pointer = null;
    c.end();
    setPageStyle(null);
  }

  Component handle(int i) {
    final bounds = c.bounds(i), enabled = !c.locked(i);
    return div(
      id: component.handleId?.call(i),
      attributes: {
        'role': 'separator',
        'data-slot': 'resizable-handle',
        'aria-orientation': c.vertical ? 'horizontal' : 'vertical',
        'aria-label': component.handleLabel?.call(i) ?? c.panels[i].id,
        'aria-controls': panelId(i),
        'aria-valuenow': '${c.layout[i].round()}',
        'aria-valuemin': '${bounds.min.round()}',
        'aria-valuemax': '${bounds.max.round()}',
        if (enabled) 'tabindex': '0' else 'aria-disabled': 'true',
        if (c.dragging == i) 'data-dragging': '',
        'style':
            'flex:0 0 ${component.handleSize}px;touch-action:none;user-select:none;cursor:${enabled ? (c.vertical ? 'row-resize' : 'col-resize') : 'default'}',
      },
      events: {
        'pointerdown': (event) {
          final e = event as web.PointerEvent;
          if (pointer != null || e.button != 0 || !enabled) return;
          measure();
          if (!c.beginDrag(i)) return;
          pointer = e.pointerId;
          origin = c.vertical ? e.viewportY : e.viewportX;
          final el = e.currentTarget as web.HTMLElement;
          el.focus();
          capturePointer(el, e.pointerId);
          if (e.pointerType != 'touch') {
            setPageStyle(c.vertical ? 'row-resize' : 'col-resize');
          }
          e.preventDefault();
        },
        'pointermove': (event) {
          final e = event as web.PointerEvent;
          if (pointer == e.pointerId) {
            c.drag(
              (c.vertical ? e.viewportY : e.viewportX) - origin,
              rtl: web.window.getComputedStyle(root!).direction == 'rtl',
            );
          }
        },
        'pointerup': release,
        'pointercancel': release,
        'lostpointercapture': release,
        'dblclick': (_) => c.toggle(i),
        'keydown': (event) {
          // A keydown with no key, like the one autofill sends, isn't a key.
          if (!isKeyEvent(event)) return;
          final e = event as web.KeyboardEvent;
          if (!e.metaKey &&
              !e.ctrlKey &&
              !e.altKey &&
              c.key(
                i,
                e.key,
                shift: e.shiftKey,
                rtl: web.window.getComputedStyle(root!).direction == 'rtl',
              )) {
            e.preventDefault();
          }
        },
        'keyup': (_) {
          if (c.dragging == null) c.end();
        },
        'blur': (_) {
          if (c.dragging == null) c.end();
        },
      },
      [],
    );
  }

  String panelStyle(int i) {
    final basis = c.panels[i].initial;
    final size = c.hasLayout
        ? 'flex:${c.layout[i]} 1 0px;--resizable-panel-size:${c.layout[i]}%'
        : 'flex:${basis == null ? 1 : 0} 1 ${basis?.css ?? "0px"}';
    return '$size;min-width:0;min-height:0;overflow:hidden';
  }

  @override
  Component build(BuildContext context) {
    c.bindObservation(
      observation,
      SdkObservationScope.of(context, placement: observation),
      label: component.label,
    );
    return div(
      id: component.id,
      attributes: {
        'data-slot': 'resizable-group',
        if (component.label case final label?) ...{
          'role': 'group',
          'aria-label': label,
        },
        'data-orientation': c.vertical ? 'vertical' : 'horizontal',
        'style': 'display:flex;flex-direction:${c.vertical ? 'column' : 'row'}',
      },
      [
        for (final (i, p) in c.panels.indexed) ...[
          if (i > 0) handle(i - 1),
          div(
            id: panelId(i),
            key: ValueKey(p.id),
            attributes: {
              'data-slot': 'resizable-panel',
              if (c.isCollapsed(i)) 'data-collapsed': '',
              if (c.isCollapsed(i) && c.layout[i] < 1e-6) 'inert': '',
              'style': panelStyle(i),
            },
            [component.panelBuilder(p)],
          ),
        ],
      ],
    );
  }
}
