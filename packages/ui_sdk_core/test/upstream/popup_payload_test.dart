import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream popup-payload.test.ts cases.
///
/// Upstream drives every popup kind through one `api`. In Dart each family
/// has its own controller, so a small adapter maps the shared steps onto it.
typedef OpenEvent = ({bool open, String reason, void Function() cancel});
typedef PayloadEvent = ({
  Object? payload,
  String reason,
  void Function() cancel,
});

String _reason(Enum reason) => switch (reason) {
  MenuReason.trigger => 'triggerPress',
  _ => reason.name,
};

abstract class Popup {
  bool get isOpen;
  Object? get trigger;
  Object? get payload;
  void press(String id, Object? payload);
  Future<Object?>? open({Object? payload});
  void close();

  /// The closest Dart counterpart of upstream `setOpen(true, {reason})`.
  void setOpenTriggerPress();

  /// The closest Dart counterpart of upstream `toggle({reason})`.
  void toggleTriggerPress();
}

typedef Create =
    Popup Function({
      void Function(OpenEvent)? onOpenChange,
      void Function(PayloadEvent)? onPayloadChange,
    });

class DialogPopup extends Popup {
  DialogPopup(this.c, {this.activeTrigger = false});
  final DialogController<Object?, Object?> c;
  final bool activeTrigger;
  @override
  bool get isOpen => c.isOpen;
  @override
  Object? get trigger => switch (c) {
    PopoverController<Object?, Object?>(:final activeTrigger)
        when this.activeTrigger =>
      activeTrigger,
    _ => c.openingTrigger,
  };
  @override
  Object? get payload => c.payload;
  @override
  void press(String id, Object? payload) => c.pressFrom(id, payload: payload);
  @override
  Future<Object?>? open({Object? payload}) => c.open(payload: payload);
  @override
  void close() => c.close();
  @override
  void setOpenTriggerPress() =>
      c.setOpen(true, reason: PopupReason.triggerPress);
  @override
  void toggleTriggerPress() => c.toggle(reason: PopupReason.triggerPress);
}

class TypedPopup<R> extends Popup {
  TypedPopup(this.c);
  final PopoverController<Object?, R> c;
  @override
  bool get isOpen => c.isOpen;
  @override
  Object? get trigger => c.activeTrigger;
  @override
  Object? get payload => c.payload;
  @override
  void press(String id, Object? payload) => c.pressFrom(id, payload: payload);
  @override
  Future<Object?>? open({Object? payload}) => c.open(payload: payload);
  @override
  void close() => c.close();
  @override
  void setOpenTriggerPress() =>
      c.setOpen(true, reason: PopupReason.triggerPress);
  @override
  void toggleTriggerPress() => c.toggle(reason: PopupReason.triggerPress);
}

class MenuPopup extends Popup {
  MenuPopup(this.c);
  final SdkMenuController c;
  @override
  bool get isOpen => c.open;
  @override
  Object? get trigger => c.activeTrigger;
  @override
  Object? get payload => c.payload;
  @override
  void press(String id, Object? payload) => c.triggerFrom(id, payload: payload);
  @override
  Future<Object?>? open({Object? payload}) =>
      payload == null ? c.show() : c.show(payload: payload);
  @override
  void close() => c.close();
  @override
  void setOpenTriggerPress() => c.setOpen(true, reason: MenuReason.trigger);
  @override
  void toggleTriggerPress() => c.toggle(reason: MenuReason.trigger);
}

void Function(PopupOpenChange<PopupReason, R>)? _open<R>(
  void Function(OpenEvent)? f,
) => f == null
    ? null
    : (e) => f((open: e.value, reason: _reason(e.reason), cancel: e.cancel));

void Function(ValueChange<Object?, PopupReason>)? _payload(
  void Function(PayloadEvent)? f,
) => f == null
    ? null
    : (e) => f((payload: e.value, reason: _reason(e.reason), cancel: e.cancel));

final Map<String, Create> popups = {
  'menu': ({onOpenChange, onPayloadChange}) => MenuPopup(
    SdkMenuController(
      const [MenuEntry('a', 'A')],
      onOpenChange: onOpenChange == null
          ? null
          : (e) => onOpenChange((
              open: e.value,
              reason: _reason(e.reason),
              cancel: e.cancel,
            )),
      onPayloadChange: onPayloadChange == null
          ? null
          : (e) => onPayloadChange((
              payload: e.value,
              reason: _reason(e.reason),
              cancel: e.cancel,
            )),
    ),
  ),
  'popover': ({onOpenChange, onPayloadChange}) => DialogPopup(
    PopoverController<Object?, Object?>(
      onOpenChange: _open(onOpenChange),
      onPayloadChange: _payload(onPayloadChange),
    ),
    activeTrigger: true,
  ),
  'dialog': ({onOpenChange, onPayloadChange}) => DialogPopup(
    DialogController<Object?, Object?>(
      onOpenChange: _open(onOpenChange),
      onPayloadChange: _payload(onPayloadChange),
    ),
  ),
  'drawer': ({onOpenChange, onPayloadChange}) => DialogPopup(
    DrawerController<Object?, Object?>(
      modal: false,
      onOpenChange: _open(onOpenChange),
      onPayloadChange: _payload(onPayloadChange),
    ),
  ),
};

final Map<String, Create> controlled = {
  ...popups,
  'alert dialog': ({onOpenChange, onPayloadChange}) => DialogPopup(
    DialogController<Object?, Object?>(
      alert: true,
      onOpenChange: _open(onOpenChange),
      onPayloadChange: _payload(onPayloadChange),
    ),
  ),
  'tooltip': ({onOpenChange, onPayloadChange}) => TypedPopup(
    TooltipController<Object?>(
      onOpenChange: _open(onOpenChange),
      onPayloadChange: _payload(onPayloadChange),
    ),
  ),
  'hover card': ({onOpenChange, onPayloadChange}) => TypedPopup(
    HoverCardController<Object?>(
      onOpenChange: _open(onOpenChange),
      onPayloadChange: _payload(onPayloadChange),
    ),
  ),
};

void main() {
  for (final MapEntry(key: name, value: create) in popups.entries) {
    group('$name payload changes', () {
      test(
        'reports the payload it opens with, then the trigger that takes it over, with no open change',
        () {
          final opens = <OpenEvent>[];
          final payloads = <PayloadEvent>[];
          final p = create(
            onOpenChange: opens.add,
            onPayloadChange: payloads.add,
          );
          p.press('a', 'Ada');
          expect(payloads.last.payload, 'Ada');
          expect(payloads.last.reason, 'triggerPress');
          p.press('b', 'Grace');
          expect(payloads.last.payload, 'Grace');
          expect(payloads.last.reason, 'triggerPress');
          expect(payloads, hasLength(2));
          expect(opens, hasLength(1));
          expect(p.isOpen, isTrue);
          expect(p.trigger, 'b');
          expect(p.payload, 'Grace');
          p.close();
        },
      );

      test(
        'the payload changes before the open, so onOpenChange reads the new one',
        () {
          final seen = <Object?>[];
          late Popup p;
          p = create(onOpenChange: (_) => seen.add(p.payload));
          p.press('a', 'Ada');
          expect(seen, ['Ada']);
          p.close();
        },
      );

      test('reopening with the same payload reports no change', () {
        final payloads = <PayloadEvent>[];
        final p = create(onPayloadChange: payloads.add);
        p.open(payload: 'Ada');
        p.close();
        p.open(payload: 'Ada');
        expect(payloads, hasLength(1));
        expect(payloads.last.payload, 'Ada');
        expect(payloads.last.reason, 'imperative');
        p.close();
      });

      test('canceling a handover keeps the previous payload', () {
        final p = create(
          onPayloadChange: (e) {
            if (e.payload == 'Grace') e.cancel();
          },
        );
        p.press('a', 'Ada');
        p.press('b', 'Grace');
        expect(p.isOpen, isTrue);
        expect(p.trigger, 'b');
        expect(p.payload, 'Ada');
        p.close();
      });

      test("a controller's new payload keeps the trigger that opened it", () {
        final p = create();
        p.press('a', 'Ada');
        p.open(payload: 'Grace');
        expect(p.isOpen, isTrue);
        expect(p.trigger, 'a');
        expect(p.payload, 'Grace');
        p.close();
      });

      test('a canceled open puts the previous payload back', () {
        final p = create(
          onOpenChange: (e) {
            if (e.open) e.cancel();
          },
        );
        p.press('a', 'Ada');
        expect(p.isOpen, isFalse);
        expect(p.payload, isNull);
      });

      test(
        'a canceled open puts the previous payload back when the app cancels hearing it',
        () {
          final p = create(
            onPayloadChange: (e) {
              if (e.payload == null) e.cancel();
            },
            onOpenChange: (e) {
              if (e.open) e.cancel();
            },
          );
          p.press('a', 'Ada');
          expect(p.isOpen, isFalse);
          expect(p.payload, isNull);
        },
      );

      test('a canceled open reports the payload it puts back', () {
        var canceling = false;
        final heard = <Object?>[];
        final p = create(
          onPayloadChange: (e) => heard.add(e.payload),
          onOpenChange: (e) {
            if (e.open && canceling) e.cancel();
          },
        );
        p.press('a', 'Ada');
        p.close();
        canceling = true;
        p.press('b', 'Grace');
        expect(heard.last, 'Ada');
        canceling = false;
        p.press('a', 'Ada');
        expect((p.isOpen, p.payload), (true, 'Ada'));
        expect(heard.last, 'Ada');
        p.close();
      });
    });
  }

  for (final MapEntry(key: name, value: create) in controlled.entries) {
    group('$name controller opens while open', () {
      test(
        'a new payload replaces the shown one, with reason imperative and the same promise',
        () {
          final opens = <OpenEvent>[];
          final payloads = <PayloadEvent>[];
          final p = create(
            onOpenChange: opens.add,
            onPayloadChange: payloads.add,
          );
          final first = p.open(payload: 'Ada');
          payloads.clear();
          final second = p.open(payload: 'Grace');
          expect(second, same(first));
          expect(payloads, hasLength(1));
          expect(payloads.last.payload, 'Grace');
          expect(payloads.last.reason, 'imperative');
          expect(opens, hasLength(1));
          expect(p.isOpen, isTrue);
          expect(p.payload, 'Grace');
          p.close();
        },
      );

      test('canceling the new payload keeps the shown one', () {
        final p = create(
          onPayloadChange: (e) {
            if (e.payload == 'Grace') e.cancel();
          },
        );
        final first = p.open(payload: 'Ada');
        expect(p.open(payload: 'Grace'), same(first));
        expect(p.isOpen, isTrue);
        expect(p.payload, 'Ada');
        p.close();
      });

      test(
        'an open without a payload, or with the same one, changes nothing',
        () {
          final payloads = <PayloadEvent>[];
          final p = create(onPayloadChange: payloads.add);
          p.open(payload: 'Ada');
          p.open();
          p.open(payload: 'Ada');
          expect(payloads, hasLength(1));
          expect(p.isOpen, isTrue);
          expect(p.payload, 'Ada');
          p.close();
        },
      );

      test(
        'setOpen and toggle carry no payload, so the payload hears imperative',
        () {
          final opens = <OpenEvent>[];
          final payloads = <PayloadEvent>[];
          final p = create(
            onOpenChange: opens.add,
            onPayloadChange: payloads.add,
          );
          for (final open in [p.setOpenTriggerPress, p.toggleTriggerPress]) {
            p.open(payload: 'Ada');
            p.close();
            payloads.clear();
            open();
            expect(opens.last.open, isTrue);
            expect(opens.last.reason, 'triggerPress');
            expect(payloads, hasLength(1));
            expect(payloads.single.payload, isNull);
            expect(payloads.single.reason, 'imperative');
            p.close();
          }
        },
      );
    });
  }

  group('payload changes elsewhere', () {
    test('an alert dialog reports the payload it opens with', () {
      final payloads = <ValueChange<Object?, PopupReason>>[];
      final c = DialogController<Object?, Object?>(
        alert: true,
        onPayloadChange: payloads.add,
      );
      c.open(payload: 'Delete Roadmap.pdf?');
      expect(payloads.single.value, 'Delete Roadmap.pdf?');
      expect(payloads.single.reason, PopupReason.imperative);
      c.close();
    });

    test('a context area that takes an open menu over reports its payload', () {
      final payloads = <Object?>[];
      final c = SdkMenuController(const [
        MenuEntry('a', 'A'),
      ], onPayloadChange: (e) => payloads.add(e.value));
      c.triggerFrom(
        'a',
        payload: 'Ada',
        toggle: false,
        reason: MenuReason.contextTrigger,
      );
      c.triggerFrom(
        'b',
        payload: 'Grace',
        toggle: false,
        reason: MenuReason.contextTrigger,
      );
      expect(payloads, ['Ada', 'Grace']);
      expect(c.open, isTrue);
      expect(c.activeTrigger, 'b');
      c.close();
    });

    test('a submenu reports no payload of its own', () {
      // Dart submenus are pages of one controller, so opening one must not
      // touch the payload the root opened with.
      final payloads = <Object?>[];
      final c = SdkMenuController(const [
        MenuEntry(
          'more',
          'More',
          kind: MenuEntryKind.submenu,
          children: [MenuEntry('x', 'X')],
        ),
      ], onPayloadChange: (e) => payloads.add(e.value));
      c.show(payload: 'Ada');
      expect(c.enter('more'), isTrue);
      expect(payloads, ['Ada']);
      expect(c.payload, 'Ada');
      c.close();
    });
  });
}
