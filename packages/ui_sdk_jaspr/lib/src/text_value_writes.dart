import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

@JS('Object.getOwnPropertyDescriptor')
external _Descriptor? _descriptor(JSObject target, String property);
@JS('Object.getPrototypeOf')
external JSObject _prototype(JSObject target);
@JS('Object.defineProperty')
external void _define(JSObject target, String property, _Descriptor descriptor);
@JS('Reflect.deleteProperty')
external bool _delete(JSObject target, String property);

extension type _Descriptor._(JSObject _) implements JSObject {
  external factory _Descriptor({
    bool configurable,
    bool enumerable,
    JSFunction get,
    JSFunction set,
  });
  external bool get configurable;
  external bool get enumerable;
  @JS('get')
  external JSFunction? get reader;
  @JS('set')
  external JSFunction? get writer;
}

final _listeners = Expando<Set<void Function()>>();
final _restores = Expando<void Function()>();

/// Watch a text control's value setter, which does not dispatch an input event.
void Function() watchTextWrites(
  web.HTMLElement field,
  void Function() listener,
) {
  final listeners = _listeners[field] ??= {};
  if (listeners.isEmpty) {
    _restores[field] = _intercept(field, () {
      for (final notify in listeners.toList()) {
        notify();
      }
    });
  }
  listeners.add(listener);
  return () {
    listeners.remove(listener);
    if (listeners.isEmpty) {
      _restores[field]?.call();
      _restores[field] = null;
      _listeners[field] = null;
    }
  };
}

void Function() _intercept(web.HTMLElement field, void Function() notify) {
  final own = _descriptor(field, 'value');
  final base = own ?? _descriptor(_prototype(field), 'value');
  final read = base?.reader, write = base?.writer;
  if (read == null || write == null || own?.configurable == false) return () {};
  bool active = true;
  final setter = ((JSAny? value) {
    write.callAsFunction(field, value);
    if (active) notify();
  }).toJS;
  _define(
    field,
    'value',
    _Descriptor(
      configurable: true,
      enumerable: base!.enumerable,
      get: read,
      set: setter,
    ),
  );
  return () {
    active = false;
    if (_descriptor(field, 'value')?.writer != setter) return;
    if (own == null) {
      _delete(field, 'value');
    } else {
      _define(field, 'value', own);
    }
  };
}

/// Write as a user edit, so framework value trackers also see the input event.
void clearTextAsUser(web.HTMLElement field) {
  final prototype = field.isA<web.HTMLTextAreaElement>()
      ? _textareaPrototype
      : _inputPrototype;
  _descriptor(prototype, 'value')!.writer!.callAsFunction(field, ''.toJS);
  field.dispatchEvent(
    web.Event('input', web.EventInit(bubbles: true, composed: true)),
  );
}

@JS('HTMLTextAreaElement.prototype')
external JSObject get _textareaPrototype;
@JS('HTMLInputElement.prototype')
external JSObject get _inputPrototype;
