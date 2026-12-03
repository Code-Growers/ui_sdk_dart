import 'package:ui_sdk_core/ui_sdk_core.dart' show CanvasPoint;
import 'package:universal_web/web.dart' as web;

/// A noninteractive copy above the page that follows the pointer by its original grab offset.
class DragPreview {
  DragPreview._(this.element, this._from);
  final web.HTMLElement element;
  final CanvasPoint _from;

  void move(double x, double y) {
    element.style.translate = '${x - _from.x}px ${y - _from.y}px';
  }

  void remove() => element.remove();
}

DragPreview bindDragPreview(web.HTMLElement source, CanvasPoint from) {
  final doc = source.ownerDocument!, bounds = source.getBoundingClientRect();
  final style = (doc.defaultView ?? web.window).getComputedStyle(source);
  final copy = source.cloneNode(true) as web.HTMLElement;
  // Joining these named groups can change the original radio or disclosure.
  const groups = 'input[type=radio][name],details[name]';
  void isolate(web.Element el) {
    el.removeAttribute('id');
    if (el.matches(groups)) el.removeAttribute('name');
    // Explicit form owners would submit the copy along with the live control.
    el.removeAttribute('form');
  }

  isolate(copy);
  final descendants = copy.querySelectorAll('[id],[form],$groups');
  for (var i = 0; i < descendants.length; i++) {
    isolate(descendants.item(i) as web.Element);
  }
  copy.removeAttribute('tabindex');
  copy.inert = true;
  copy.setAttribute('aria-hidden', 'true');
  copy.setAttribute('data-drag-preview', '');
  for (final name in [
    'color',
    'font-family',
    'font-size',
    'font-style',
    'font-weight',
    'letter-spacing',
    'line-height',
    'text-align',
    'text-transform',
    'direction',
    'background-color',
    for (final side in ['top', 'right', 'bottom', 'left']) ...[
      'padding-$side',
      'border-$side-width',
      'border-$side-style',
      'border-$side-color',
    ],
    for (final corner in [
      'top-left',
      'top-right',
      'bottom-right',
      'bottom-left',
    ])
      'border-$corner-radius',
  ]) {
    copy.style.setProperty(name, style.getPropertyValue(name));
  }
  copy.style
    ..position = 'fixed'
    ..inset = 'auto'
    ..left = '${bounds.left}px'
    ..top = '${bounds.top}px'
    ..width = '${bounds.width}px'
    ..height = '${bounds.height}px'
    ..margin = '0'
    ..boxSizing = 'border-box'
    ..overflow = 'visible'
    ..pointerEvents = 'none'
    ..zIndex = '2147483647'
    ..translate = 'none';
  doc.body!.appendChild(copy);
  try {
    copy.popover = 'manual';
    copy.showPopover();
  } catch (_) {
    // Older browsers use the fixed copy above the document content.
    copy.removeAttribute('popover');
  }
  return DragPreview._(copy, from);
}
