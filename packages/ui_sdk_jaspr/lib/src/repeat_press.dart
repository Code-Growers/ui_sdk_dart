import 'input_event.dart' show isKeyEvent;

import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'pointer_position.dart';
import 'drag_session.dart';
import 'input_source.dart';

/// Owns the document listeners for a button's active pointer press, even if a
/// release occurs outside the button or the button reaches a disabled bound.
class RepeatButtonPointer {
  void Function()? _unbind, _stale;
  web.PointerEvent? _down;
  final _click = DragClickGuard();

  void start(
    web.PointerEvent down, {
    required bool Function() disabled,
    required bool Function(web.MouseEvent event) step,
    required void Function() end,
    void Function()? mouseFocus,
  }) {
    // A new primary press of the same kind ends a press that missed its
    // release, and commits it, before the new one starts.
    final previous = _down;
    if (_unbind != null &&
        previous != null &&
        !down.defaultPrevented &&
        down.button == 0 &&
        down.isPrimary &&
        down.pointerType == previous.pointerType &&
        down.pointerId != previous.pointerId) {
      _stale?.call();
    }
    if (_unbind != null ||
        down.defaultPrevented ||
        down.button != 0 ||
        (!down.isPrimary &&
            down.pointerType != 'mouse' &&
            down.pointerType.isNotEmpty) ||
        disabled()) {
      return;
    }
    final el = down.currentTarget as web.HTMLElement;
    final doc = el.ownerDocument!, view = doc.defaultView ?? web.window;
    final touch = down.pointerType == 'touch' || down.pointerType == 'pen';
    down.preventDefault();
    if (!touch) mouseFocus?.call();
    final rect = el.getBoundingClientRect();
    final press = RepeatPress(
      deferTap: touch,
      disabled: disabled,
      step: () => InputSource.run(down, () => step(down)),
      onHold: () => el.setAttribute('data-held', ''),
    );
    late final JSFunction move, release, key, blur, menu;
    void detach() {
      _unbind = null;
      _stale = null;
      _down = null;
      doc.removeEventListener('pointermove', move);
      doc.removeEventListener('pointerup', release, true.toJS);
      doc.removeEventListener('pointercancel', release, true.toJS);
      doc.removeEventListener('keydown', key, true.toJS);
      if (touch) doc.removeEventListener('contextmenu', menu);
      el.removeEventListener('blur', blur);
      view.removeEventListener('blur', blur);
      el.removeAttribute('data-holding');
      el.removeAttribute('data-held');
    }

    void finish(web.Event event, bool cancelled) {
      if (_unbind == null) return;
      detach();
      if ((cancelled || press.held) && event.type != 'pointercancel') {
        final released =
            event.type == 'pointerup' || event.type == 'pointermove';
        _click.arm(
          pointer: released ? null : down.pointerId,
          untilRelease: !released,
          touch: down.pointerType == 'touch',
        );
      }
      InputSource.run(down, () {
        press.end(
          cancelled: cancelled,
          tap: () => step(event as web.MouseEvent),
        );
        end();
      });
    }

    move = ((web.PointerEvent event) {
      if (event.pointerId != down.pointerId) return;
      if (event.pointerType == 'mouse' && event.buttons == 0) {
        finish(event, false);
        return;
      }
      press.inside =
          event.viewportX >= rect.left &&
          event.viewportX <= rect.right &&
          event.viewportY >= rect.top &&
          event.viewportY <= rect.bottom;
    }).toJS;
    release = ((web.PointerEvent event) {
      if (event.pointerId == down.pointerId) {
        finish(event, event.type == 'pointercancel');
      }
    }).toJS;
    key = ((web.KeyboardEvent event) {
      if (!isKeyEvent(event)) return;
      if (event.key != 'Escape') return;
      event.preventDefault();
      event.stopPropagation();
      finish(event, true);
    }).toJS;
    blur = ((web.Event event) => finish(event, true)).toJS;
    menu = ((web.Event event) => event.preventDefault()).toJS;
    _unbind = () {
      detach();
      press.end(cancelled: true);
    };
    _stale = () {
      detach();
      InputSource.run(down, () {
        press.end(cancelled: true);
        end();
      });
    };
    _down = down;
    doc.addEventListener('pointermove', move);
    // Heard in capture, before a handler in the page can stop the release.
    doc.addEventListener('pointerup', release, true.toJS);
    doc.addEventListener('pointercancel', release, true.toJS);
    doc.addEventListener('keydown', key, true.toJS);
    if (touch) doc.addEventListener('contextmenu', menu);
    el.addEventListener('blur', blur);
    view.addEventListener('blur', blur);
    el.setAttribute('data-holding', '');
    press.start();
  }

  void dispose() {
    _unbind?.call();
    _click.clear();
  }
}
