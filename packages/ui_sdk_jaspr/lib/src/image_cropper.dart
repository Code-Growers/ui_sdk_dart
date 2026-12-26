import 'input_event.dart' show isKeyEvent;
import 'client_render.dart';
import 'fieldset_state.dart';
import 'pointer_position.dart';
import 'primitive.dart' show SdkObservationScope;

import 'package:universal_web/js_interop.dart';

import 'dart:math' as math;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

class SdkImageCropper extends StatefulComponent {
  const SdkImageCropper({
    super.key,
    required this.id,
    required this.label,
    required this.src,
    required this.controller,
    this.observe = true,
    this.showGrid = true,
  });
  final String id, label, src;

  /// Registers the cropper for agent observation. A typed primitive that
  /// hosts the cropper observes it instead.
  final bool observe;
  final ImageCropperController controller;
  final bool showGrid;
  @override
  State<SdkImageCropper> createState() => _Cropper();
}

class _Cropper extends State<SdkImageCropper>
    with FieldsetState<SdkImageCropper> {
  ImageCropperController get c => component.controller;
  final observation = ValueObservationBinding<Object?>();
  final wheel = CropWheelGesture();
  late final escape = ((web.KeyboardEvent e) {
    if (!isKeyEvent(e)) return;
    if (e.key == 'Escape' && pointer != null) {
      // A dialog around the cropper doesn't close on it.
      e.preventDefault();
      e.stopPropagation();
      cancelPointer();
    }
  }).toJS;
  final root = GlobalNodeKey<web.HTMLElement>();
  @override
  web.HTMLElement? get fieldsetControl => root.currentNode;
  bool get disabled => c.disabled || fieldsetDisabled;
  @override
  void onFieldsetDisabledChanged(bool disabled) {
    if (disabled && pointer != null) cancelPointer();
  }

  void cancelPointer() {
    pointer = null;
    fingers.clear();
    c.cancelDrag();
  }

  int? pointer;
  final fingers = <int, (double, double)>{};
  double initialDistance = 0, initialX = 0, initialY = 0;
  web.DOMRect get frameBounds => web.document
      .getElementById('${component.id}-view')!
      .getBoundingClientRect();
  (double, double, double) get pinchGeometry {
    final a = fingers.values.first, b = fingers.values.last, rect = frameBounds;
    final dx = b.$1 - a.$1, dy = b.$2 - a.$2;
    return (
      math.sqrt(dx * dx + dy * dy),
      ((a.$1 + b.$1) / 2 - rect.x) / rect.width,
      ((a.$2 + b.$2) / 2 - rect.y) / rect.height,
    );
  }

  double sx = 0, sy = 0, scale = 1;
  int request = 0;
  void update() {
    setState(() {});
    if (request == c.focusRequest) return;
    request = c.focusRequest;
    if (kIsWeb) {
      (web.document.getElementById(
        '${component.id}-selection',
      ) as web.HTMLElement?)?.focus();
    }
  }

  @override
  void initState() {
    super.initState();
    bindSource();
    request = c.focusRequest;
    if (kIsWeb) web.document.addEventListener('keydown', escape, true.toJS);
    if (rendersOnClient(context)) c.addListener(update);
  }

  void bindSource() {
    final source = component.src;
    c.startImage(source);
    if (kIsWeb && c.inferDimensions) {
      context.binding.addPostFrameCallback(() {
        if (!mounted || component.src != source) return;
        final img = web.document.getElementById(
          '${component.id}-image',
        ) as web.HTMLImageElement?;
        if (img?.complete == true) {
          c.loadImage(source, img!.naturalWidth, img.naturalHeight);
        }
      });
    }
  }

  @override
  void didUpdateComponent(SdkImageCropper old) {
    super.didUpdateComponent(old);
    if (old.controller != c) {
      wheel.dispose();
      old.controller.removeListener(update);
      request = c.focusRequest;
      if (rendersOnClient(context)) c.addListener(update);
      pointer = null;
      fingers.clear();
    }
    if (old.src != component.src || old.controller != c) bindSource();
  }

  @override
  void dispose() {
    observation.dispose();
    if (kIsWeb) {
      web.document.removeEventListener('keydown', escape, true.toJS);
    }
    wheel.dispose();
    c.removeListener(update);
    super.dispose();
  }

  Map<String, void Function(web.Event)> gestures(CropHandle h) => {
    'pointerdown': (event) {
      final e = event as web.PointerEvent;
      if (disabled || e.button != 0) return;
      if (pointer != null) {
        if (!c.frame ||
            fingers.length != 1 ||
            fingers.containsKey(e.pointerId)) {
          return;
        }
        fingers[e.pointerId] = (e.viewportX, e.viewportY);
        e.stopPropagation();
        capturePointer((e.currentTarget as web.Element), e.pointerId);
        c.rebase();
        final (distance, x, y) = pinchGeometry;
        initialDistance = distance;
        initialX = x;
        initialY = y;
        return;
      }
      if (c.frame) fingers[e.pointerId] = (e.viewportX, e.viewportY);
      e.stopPropagation();
      pointer = e.pointerId;
      sx = e.viewportX;
      sy = e.viewportY;
      scale =
          web.document
              .getElementById('${component.id}-view')!
              .getBoundingClientRect()
              .width /
          (c.frame ? c.value.width : c.shownWidth);
      capturePointer((e.currentTarget as web.Element), e.pointerId);
      c.begin();
    },
    'pointermove': (event) {
      final e = event as web.PointerEvent;
      if (fingers.containsKey(e.pointerId)) {
        fingers[e.pointerId] = (e.viewportX, e.viewportY);
        if (fingers.length == 2) {
          e.stopPropagation();
          final (d, x, y) = pinchGeometry;
          if (initialDistance > 0) {
            c.pinch(
              d / initialDistance,
              startX: initialX,
              startY: initialY,
              focalX: x,
              focalY: y,
            );
          }
          return;
        }
      }
      if (pointer != e.pointerId || scale <= 0) return;
      e.stopPropagation();
      final direction = c.frame ? -1 : 1;
      c.adjust(
        h,
        (e.viewportX - sx) / scale * direction,
        (e.viewportY - sy) / scale * direction,
        reason: CropReason.drag,
        keepRatio: e.shiftKey,
      );
    },
    'pointercancel': (event) {
      final id = (event as web.PointerEvent).pointerId;
      if (pointer == id || fingers.containsKey(id)) cancelPointer();
    },
    for (final type in ['pointerup', 'lostpointercapture'])
      type: (event) {
        final id = (event as web.PointerEvent).pointerId;
        if (fingers.remove(id) != null && fingers.isNotEmpty) {
          event.stopPropagation();
          pointer = fingers.keys.first;
          final (x, y) = fingers.values.first;
          sx = x;
          sy = y;
          scale = frameBounds.width / c.value.width;
          c.rebase();
          return;
        }
        if (pointer != id) return;
        event.stopPropagation();
        pointer = null;
        c.finish();
      },
    'keydown': (event) {
      // A keydown with no key, like the one autofill sends, isn't a key.
      if (!isKeyEvent(event)) return;
      final e = event as web.KeyboardEvent;
      if (!disabled &&
          !e.ctrlKey &&
          !e.metaKey &&
          !e.altKey &&
          c.key(
            h,
            e.key,
            shift: e.shiftKey,
            scale: frameBounds.width / (c.frame ? c.value.width : c.shownWidth),
          )) {
        e.preventDefault();
        e.stopPropagation();
      }
    },
  };
  @override
  Component build(BuildContext context) {
    c.bindObservation(
      observation,
      component.observe
          ? SdkObservationScope.of(context, placement: observation)
          : null,
      label: component.label,
    );
    final w = component,
        v = c.value,
        s = c.selectionBox,
        b = c.imageBox,
        turned = v.rotation % 180 != 0;
    // With nothing to drag, a touch scrolls the page.
    final touch = disabled || c.crop == null ? '' : ';touch-action:none';
    String box(double x, double y, double width, double height) =>
        'position:absolute;left:${x * 100}%;top:${y * 100}%;width:${width * 100}%;height:${height * 100}%';
    Map<String, String> sliderAttrs(CropHandle h) {
      final (min, now, max) = c.handleRange(h);
      return {
        'tabindex': disabled ? '-1' : '0',
        'role': 'slider',
        'aria-label': h.label,
        'aria-roledescription': h == CropHandle.move
            ? 'crop area'
            : 'resize handle',
        'aria-valuemin': '$min',
        'aria-valuenow': '$now',
        'aria-valuemax': '$max',
        'aria-valuetext': c.valueText(h),
        if (h.vertical || h.horizontal)
          'aria-orientation': h.vertical ? 'vertical' : 'horizontal',
        if (disabled) 'aria-disabled': 'true',
      };
    }

    return div(
      key: root,
      id: w.id,
      attributes: {
        'role': 'group',
        'aria-label': w.label,
        'data-slot': 'image-cropper-root',
        'data-status': c.status.name,
        'data-mode': c.frame ? 'frame' : 'box',
        if (c.status == CropLoadStatus.loading) 'aria-busy': 'true',
        'data-shape': c.circle ? 'circle' : 'rectangle',
      },
      [
        div(
          id: '${w.id}-view',
          events: {
            'wheel': (event) {
              final e = event as web.WheelEvent;
              if (!c.frame || c.crop == null || disabled) return;
              final bounds = frameBounds;
              final unit = switch (e.deltaMode) {
                1 => 16,
                2 => bounds.height,
                _ => 1,
              };
              if (wheel.update(
                c,
                e.deltaY * unit,
                (e.viewportX - bounds.x) / bounds.width,
                (e.viewportY - bounds.y) / bounds.height,
              )) {
                e.preventDefault();
              }
            },
          },
          attributes: {
            'data-slot': 'image-cropper-viewport',
            'style':
                'position:relative;overflow:hidden;aspect-ratio:${c.viewportRatio}${c.frame ? touch : ''}',
          },
          [
            div(
              attributes: {
                'style':
                    '${box(b.x, b.y, b.w, b.h)};pointer-events:none;transform:scale(${v.flipX ? -1 : 1},${v.flipY ? -1 : 1})',
              },
              [
                img(
                  id: '${w.id}-image',
                  key: ValueKey(w.src),
                  src: w.src,
                  events: {
                    'load': (e) {
                      final image = e.currentTarget as web.HTMLImageElement;
                      c.loadImage(
                        w.src,
                        image.naturalWidth,
                        image.naturalHeight,
                      );
                    },
                    'error': (_) => c.failImage(w.src),
                  },
                  alt: w.label,
                  attributes: {
                    'data-slot': 'image-cropper-image',
                    'draggable': 'false',
                    'style':
                        'position:absolute;left:50%;top:50%;width:${turned ? 100 * c.width / c.height : 100}%;height:${turned ? 100 * c.height / c.width : 100}%;max-width:none;transform:translate(-50%,-50%) rotate(${v.rotation}deg)',
                  },
                ),
              ],
            ),
            if (c.crop != null)
              div(
                id: '${w.id}-selection',
                attributes: {
                  ...sliderAttrs(CropHandle.move),
                  'data-slot': 'image-cropper-selection',
                  'style':
                      '${box(s.x, s.y, s.w, s.h)};border-radius:${c.circle ? '50%' : '0'};box-sizing:border-box;border:2px solid white;box-shadow:0 0 0 200vmax #0007;cursor:move${c.frame ? '' : touch}',
                },
                events: gestures(CropHandle.move),
                [
                  if (w.showGrid)
                    div(
                      attributes: {
                        'data-slot': 'image-cropper-grid',
                        'aria-hidden': 'true',
                        if (c.dragging) 'data-dragging': '',
                        'style':
                            'position:absolute;inset:0;pointer-events:none;border-radius:inherit;opacity:${c.dragging ? 1 : 0};background-image:linear-gradient(to right,transparent calc(100% - 1px),#fff9 0),linear-gradient(to bottom,transparent calc(100% - 1px),#fff9 0);background-size:33.333333% 100%,100% 33.333333%',
                      },
                      [],
                    ),
                ],
              ),
            if (!c.frame && c.crop != null)
              for (final h in CropHandle.values.skip(1))
                div(
                  attributes: {
                    ...sliderAttrs(h),
                    'data-slot': 'image-cropper-handle',
                    'data-handle': h.name,
                    'data-position': h.name,
                    'style':
                        'position:absolute;left:${(s.x + s.w * h.across) * 100}%;top:${(s.y + s.h * h.down) * 100}%;transform:translate(-50%,-50%);width:12px;height:12px;background:white;border:1px solid black;cursor:${h.name}-resize$touch',
                  },
                  events: gestures(h),
                  [],
                ),
          ],
        ),
        input(
          type: InputType.range,
          value: '${c.zoom}',
          disabled: c.disabled || c.crop == null,
          attributes: {
            'data-slot': 'image-cropper-zoom',
            'aria-label': 'Zoom',
            'aria-valuetext': '${(c.zoom * 100).round()}%',
            'min': '1',
            'max': '${c.maxZoom}',
            'step': 'any',
          },
          events: {
            'input': (e) {
              final el = e.currentTarget as web.HTMLInputElement;
              c.setZoom(el.valueAsNumber.toDouble(), continuous: true);
              el.value = '${c.zoom}';
            },
            'change': (_) => c.finishZoom(),
          },
        ),
        for (final (name, action) in <(String, void Function())>[
          ('Zoom in', () => c.setZoom(c.zoom * 1.25)),
          ('Zoom out', () => c.setZoom(c.zoom / 1.25)),
          ('Rotate', () => c.rotate()),
          ('Flip horizontally', () => c.flip()),
          ('Flip vertically', () => c.flip(horizontal: false)),
          ('Reset', c.reset),
        ])
          button(
            type: ButtonType.button,
            disabled: c.disabled || c.crop == null,
            attributes: {
              if (name == 'Rotate') 'data-slot': 'image-cropper-rotate',
              if (name.startsWith('Flip')) ...{
                'data-slot': 'image-cropper-flip',
                'data-direction': name == 'Flip vertically'
                    ? 'vertical'
                    : 'horizontal',
              },
            },
            onClick: action,
            [.text(name)],
          ),
      ],
    );
  }
}
