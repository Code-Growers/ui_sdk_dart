import 'package:universal_web/web.dart' as web;

// Fields that read their controls' validity again when a component changes it
// in a way no event reports.
final _validityListeners = <void Function(web.HTMLElement)>{};

/// Calls [listener] with the control whenever a component changes its custom
/// validity through [setComponentValidity]. Returns a cleanup.
void Function() onValidityChange(void Function(web.HTMLElement) listener) {
  _validityListeners.add(listener);
  return () => _validityListeners.remove(listener);
}

typedef _Held = ({String message, String app});

// The message a component holds on a control, and the app's own message it
// replaced. Kept by element, so a component that binds again picks up what
// the element already carries.
final _held = Expando<_Held>();

/// Sets a native control's custom validity from a component's own check, like
/// a date picker's text that isn't a date, and tells fields around it. An
/// empty message gives the control back the message the app had set, unless
/// the app set another one since. A control barred from validation, like a
/// disabled one, reports no message, so there it's taken to still hold the
/// component's.
void setComponentValidity(web.HTMLInputElement el, String message) {
  final held = _held[el];
  if ((held?.message ?? '') == message) return;
  if (message.isNotEmpty) {
    _held[el] = (
      message: message,
      app: held?.app ?? (el.validity.customError ? el.validationMessage : ''),
    );
    el.setCustomValidity(message);
  } else {
    _held[el] = null;
    if (!el.willValidate || el.validationMessage == held!.message) {
      el.setCustomValidity(held!.app);
    }
  }
  for (final listener in _validityListeners.toList()) {
    listener(el);
  }
}
