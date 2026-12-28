import 'input_event.dart' show isKeyEvent;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Supplies native button keyboard activation to a custom focusable element.
void activateCustomButtonKey(
  web.KeyboardEvent event,
  web.Element node,
  bool down,
) {
  if (event.target != node || (event.key != 'Enter' && event.key != ' ')) {
    return;
  }
  event.preventDefault();
  if ((event.key == 'Enter' && down && !event.repeat) ||
      (event.key == ' ' && !down)) {
    withChangeSource(
      event.isTrusted ? ChangeSource.keyboard : currentChangeSource,
      () => clickElement(node),
    );
  }
}

/// Clicks [node], which may be an SVG element: those have no `click()`, so
/// they get a dispatched click instead.
void clickElement(web.Element node) {
  if (node.isA<web.HTMLElement>()) return (node as web.HTMLElement).click();
  node.dispatchEvent(
    web.MouseEvent(
      'click',
      web.MouseEventInit(bubbles: true, cancelable: true, composed: true),
    ),
  );
}

ChangeSource buttonActivationSource(
  web.Event event, {
  bool keyboardClick = false,
}) {
  if (currentChangeSource != ChangeSource.programmatic) {
    return currentChangeSource;
  }
  if (!event.isTrusted) return ChangeSource.programmatic;
  if (event.isA<web.PointerEvent>()) {
    final pointer = event as web.PointerEvent;
    switch (pointer.pointerType) {
      case 'mouse':
        return ChangeSource.mouse;
      case 'touch':
        return ChangeSource.touch;
      case 'pen':
        return ChangeSource.pen;
    }
  }
  if (event.isA<web.MouseEvent>() && (event as web.MouseEvent).detail > 0) {
    return ChangeSource.mouse;
  }
  return keyboardClick ? ChangeSource.keyboard : ChangeSource.virtual;
}

class ButtonElementBinding {
  final node = GlobalNodeKey<web.HTMLElement>();

  bool keyboardClick = false;

  void key(web.KeyboardEvent event, bool down, bool custom) {
    if (!isKeyEvent(event)) return;
    if (event.target != node.currentNode ||
        (event.key != 'Enter' && event.key != ' ')) {
      return;
    }
    keyboardClick = event.isTrusted;
    if (node.currentNode case final element? when custom) {
      activateCustomButtonKey(event, element, down);
    }
    if (!down) scheduleMicrotask(() => keyboardClick = false);
  }

  Component render({
    String? id,
    String tag = 'button',
    ButtonType type = ButtonType.button,
    required Map<String, String> attributes,
    required Component child,
    required bool disabled,
    required bool focusableWhenDisabled,
    bool pending = false,
    int? tabIndex,
    void Function()? onFocus,
    bool Function(web.KeyboardEvent)? onKeyDown,
    required void Function(web.Event event) activate,
  }) {
    final native = tag == 'button';
    final link =
        (tag == 'a' && attributes.containsKey('href')) ||
        attributes['role'] == 'link';
    final custom = !native && !link;
    return Component.element(
      key: node,
      id: id,
      tag: tag,
      attributes: {
        for (final entry in attributes.entries)
          if (entry.key != 'type' ||
              native ||
              tag == 'input' ||
              tag.contains('-') ||
              !const {'button', 'submit', 'reset'}.contains(entry.value))
            entry.key: entry.value,
        if (native) 'type': type.name,
        if (native && disabled && !focusableWhenDisabled) 'disabled': '',
        if (custom) 'role': 'button',
        // An app's own tabindex stays, except in a group that moves its tab stop.
        if (tabIndex != null)
          'tabindex': tabIndex.toString()
        else if (!attributes.containsKey('tabindex'))
          if (!native && disabled && !focusableWhenDisabled)
            'tabindex': '-1'
          else if (custom)
            'tabindex': '0',
        if (disabled) 'data-disabled': '',
        if (pending) 'data-pending': '',
        if (disabled || pending) 'aria-disabled': 'true',
        if (pending) 'aria-busy': 'true',
      },
      events: {
        'pointerdown': (_) => keyboardClick = false,
        'blur': (_) => keyboardClick = false,
        if (onFocus != null) 'focus': (_) => onFocus(),
        'keydown': (event) {
          // A keydown with no key, like the one autofill sends, isn't a key.
          if (!isKeyEvent(event)) return;
          final e = event as web.KeyboardEvent;
          if (onKeyDown?.call(e) == true) {
            e.preventDefault();
          } else {
            key(e, true, custom);
          }
        },
        'keyup': (event) {
          if (isKeyEvent(event)) key(event as web.KeyboardEvent, false, custom);
        },
        'click': (event) {
          if (disabled || pending) {
            event.preventDefault();
            return;
          }
          withChangeSource(
            buttonActivationSource(event, keyboardClick: keyboardClick),
            () => activate(event),
          );
          keyboardClick = false;
        },
      },
      children: [child],
    );
  }
}
