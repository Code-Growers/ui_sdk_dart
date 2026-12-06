@TestOn('browser')
library;

import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Ports of upstream popup-in-form.test.ts "a method dialog form ..." and
/// dialog-form-prevented.test.tsx: a `method="dialog"` form closes its popup
/// with the submitter's value, one whose submit a handler prevents leaves it
/// open, like a native `<dialog>`, and one a handler only stops still closes.
enum Handle { none, prevent, stop }

Component _form() => Component.element(
  tag: 'form',
  id: 'edit-form',
  attributes: {'method': 'dialog'},
  children: [
    Component.element(
      tag: 'button',
      id: 'save',
      attributes: {'value': 'save'},
      children: [.text('Save')],
    ),
  ],
);

Future<List<(bool, PopupReason, String?)>> _submit(Handle handle) async {
  final form = web.document.getElementById('edit-form') as web.HTMLFormElement;
  form.addEventListener(
    'submit',
    ((web.Event e) {
      if (handle == Handle.prevent) e.preventDefault();
      if (handle == Handle.stop) e.stopPropagation();
    }).toJS,
  );
  form.requestSubmit(web.document.getElementById('save') as web.HTMLElement);
  for (var i = 0; i < 3; i++) {
    await pumpEventQueue();
    await Future<void>.delayed(const Duration(milliseconds: 16));
  }
  return const [];
}

void main() {
  for (final (handle, closes) in [
    (Handle.none, true),
    (Handle.prevent, false),
    (Handle.stop, true),
  ]) {
    final name = switch (handle) {
      Handle.none => 'closes the dialog with its submitter\'s value',
      Handle.prevent => 'whose submit is prevented leaves the dialog open',
      Handle.stop => 'whose submit a handler stops still closes the dialog',
    };
    testClient('a method dialog form $name', (tester) async {
      final changes = <(bool, PopupReason, String?)>[];
      final c = DialogController<void, String>(
        initialOpen: true,
        onOpenChange: (e) => changes.add((e.value, e.reason, e.returnValue)),
      );
      tester.pumpComponent(
        SdkDialog<void, String>(
          id: 'edit',
          title: 'Edit',
          controller: c,
          content: (_) => _form(),
        ),
      );
      await pumpEventQueue();
      await _submit(handle);
      expect(changes, [if (closes) (false, PopupReason.closePress, 'save')]);
      expect(c.isOpen, !closes);
      expect(
        (web.document.getElementById('edit') as web.HTMLDialogElement).open,
        !closes,
      );
    });

    testClient('a method dialog form in a popover $name', (tester) async {
      final changes = <(bool, PopupReason, String?)>[];
      final c = PopoverController<void, String>(
        onOpenChange: (e) => changes.add((e.value, e.reason, e.returnValue)),
      );
      tester.pumpComponent(
        SdkPopover<void, String>(
          id: 'edit',
          label: 'Edit',
          trigger: 'Edit',
          controller: c,
          content: (_) => _form(),
        ),
      );
      c.open();
      await pumpEventQueue();
      changes.clear();
      await _submit(handle);
      expect(changes, [if (closes) (false, PopupReason.closePress, 'save')]);
      expect(c.isOpen, !closes);
    });
  }
}
