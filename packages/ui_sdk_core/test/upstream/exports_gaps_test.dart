import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Upstream core exports that had no Dart counterpart: the attribute helpers,
/// `isDismissal`, `isTypeaheadKey`, `parseRange`, `fileKey`, and a popup's
/// `arrow` and `backdrop` parts.
void main() {
  group('attrs', () {
    test('openAttrs writes data-open or data-closed, never both', () {
      expect(openAttrs(true), {'data-open': ''});
      expect(openAttrs(false), {'data-closed': ''});
    });

    test('checkedAttrs writes one of checked, unchecked or indeterminate', () {
      expect(checkedAttrs(CheckState.checked), {'data-checked': ''});
      expect(checkedAttrs(CheckState.unchecked), {'data-unchecked': ''});
      expect(checkedAttrs(CheckState.mixed), {'data-indeterminate': ''});
    });

    test('idPart makes a value with spaces or % safe inside an id', () {
      expect(idPart('plain-value'), 'plain-value');
      expect(idPart('a b'), 'a%20b');
      expect(idPart('50%'), '50%25');
      expect(listboxOptionId('l', 'a b'), 'l-option-a%20b');
    });
  });

  test('isDismissal is true for the reasons that dismiss a layer', () {
    expect(
      PopupReason.values.where(isDismissal),
      unorderedEquals([
        PopupReason.escapeKey,
        PopupReason.outsidePress,
        PopupReason.focusOut,
        PopupReason.windowBlur,
        PopupReason.back,
        PopupReason.swipe,
      ]),
    );
  });

  test('isTypeaheadKey: one printable character without a modifier', () {
    expect(isTypeaheadKey('a'), isTrue);
    expect(isTypeaheadKey(' '), isTrue);
    expect(isTypeaheadKey('ArrowDown'), isFalse);
    expect(isTypeaheadKey('a', ctrl: true), isFalse);
    expect(isTypeaheadKey('a', meta: true), isFalse);
    expect(isTypeaheadKey('a', alt: true), isFalse);
  });

  test('parseRange reads the numbers in a "start/end" string', () {
    expect(parseRange('1/5'), [1, 5]);
    expect(parseRange(' 2.5 / 10 '), [2.5, 10]);
    expect(parseRange('3'), [3]);
    expect(parseRange('1/'), isNull);
    expect(parseRange('a/2'), isNull);
  });

  test('fileKey stays the same for a file and differs between files', () {
    final a = Object(), b = Object();
    expect(fileKey(a), fileKey(a));
    expect(fileKey(a), isNot(fileKey(b)));
    expect(fileKey(a), startsWith('file-'));
  });

  group('popup arrow and backdrop', () {
    test('the arrow is hidden from assistive technology and follows open', () {
      final view = popupPrimitive(
        'own',
        popoverPreset,
      ).create(const SdkPopupOptions(id: 'p'));
      addTearDown(view.dispose);
      expect(view.parts.arrow.resolve(null), (open: false, ariaHidden: true));
      view.api.setOpen(true);
      expect(view.parts.arrow.resolve(null).open, isTrue);
    });

    test('a press on the backdrop is an outside press', () {
      final reasons = <PopupReason>[];
      final view = popupPrimitive('own', dialogPreset).create(
        SdkPopupOptions(
          id: 'p',
          defaultOpen: true,
          onOpenChange: (change) => reasons.add(change.reason),
        ),
      );
      addTearDown(view.dispose);
      final backdrop = view.parts.backdrop.resolve(null);
      expect(backdrop.hidden, isFalse);
      expect(backdrop.role, 'presentation');
      backdrop.press();
      expect(view.context.state.open, isFalse);
      expect(reasons, [PopupReason.outsidePress]);
      expect(view.parts.backdrop.resolve(null).hidden, isTrue);
    });
  });

  group('field parts outside a field', () {
    test('show no field state', () {
      expect(fieldOutsideState.disabled, isFalse);
      expect(fieldOutsideState.required, isFalse);
      expect(fieldOutsideState.invalid, isFalse);
      expect(fieldOutsideState.message, '');
    });

    test('write only their slot', () {
      expect(fieldOutsideAttrs(FieldOutsideSlot.label), {
        'data-slot': 'field-label',
      });
      expect(fieldOutsideAttrs(FieldOutsideSlot.error), {
        'data-slot': 'field-error',
      });
    });

    test('an error outside a field shows only when forced', () {
      expect(fieldOutsideErrorShown(const FieldPartProps()), isFalse);
      expect(
        fieldOutsideErrorShown(const FieldPartProps(visible: true)),
        isTrue,
      );
    });
  });
}
