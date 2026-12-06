import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream alignment.test.ts cases that have a Dart
/// controller counterpart.
void main() {
  group('change details', () {
    test('say why, carry extra context and cancel once', () {
      final details = ValueChange('grid', MenuReason.item);
      expect(details.reason, MenuReason.item);
      expect(details.value, 'grid');
      expect(details.cancelled, isFalse);
      details.cancel();
      details.cancel();
      expect(details.cancelled, isTrue);
    });
  });

  group('data menus', () {
    test(
      'checkbox items report through the item and the menu, with details',
      () async {
        final item = <ValueChange<bool, MenuReason>>[];
        final shared = <(String, ValueChange<bool, MenuReason>)>[];
        final grid = MenuEntry(
          'grid',
          'Grid',
          kind: MenuEntryKind.checkbox,
          onCheckedChange: item.add,
        );
        final c = SdkMenuController([
          grid,
        ], onCheckedChange: (id, change) => shared.add((id, change)));
        c.setOpen(true);
        await c.choose('grid');
        expect(item.single.value, isTrue);
        expect(item.single.reason, MenuReason.item);
        expect(shared.single.$1, 'grid');
        expect(shared.single.$2.reason, MenuReason.item);
        expect(c.checked(grid), isTrue);
      },
    );

    test('canceling a checkbox change keeps the item as it was', () async {
      const grid = MenuEntry('grid', 'Grid', kind: MenuEntryKind.checkbox);
      final c = SdkMenuController(const [
        grid,
      ], onCheckedChange: (_, change) => change.cancel());
      c.setOpen(true);
      await c.choose('grid');
      expect(c.checked(grid), isFalse);
    });

    test('radio groups report the group they belong to', () async {
      final shared = <(String, ValueChange<String, MenuReason>)>[];
      const name = MenuEntry(
        'name',
        'Name',
        kind: MenuEntryKind.radio,
        radioValue: 'name',
      );
      const date = MenuEntry(
        'date',
        'Date',
        kind: MenuEntryKind.radio,
        radioValue: 'date',
      );
      final c = SdkMenuController(const [
        MenuRadioGroup(
          'sort',
          'Sort',
          initialValue: 'name',
          children: [name, date],
        ),
      ], onRadioChange: (group, change) => shared.add((group, change)));
      c.setOpen(true);
      await c.choose('date');
      expect(shared.single.$1, 'sort');
      expect(shared.single.$2.value, 'date');
      expect(shared.single.$2.reason, MenuReason.item);
      expect(c.checked(date), isTrue);
      expect(c.checked(name), isFalse);
    });

    test('a radio group with nothing selected reports null', () {
      const a = MenuEntry('a', 'A', kind: MenuEntryKind.radio, radioValue: 'a');
      const b = MenuEntry('b', 'B', kind: MenuEntryKind.radio, radioValue: 'b');
      final c = SdkMenuController(const [
        MenuRadioGroup('g', 'G', children: [a, b]),
      ]);
      expect(c.checked(a), isFalse);
      expect(c.checked(b), isFalse);
    });
  });

  group('popup controllers', () {
    test(
      'open() resolves once the popup closes, with why and the return value',
      () async {
        final c = PopoverController<Map<String, int>, String>();
        final result = c.open(payload: {'row': 3});
        expect(c.payload, {'row': 3});
        c.close(value: 'saved');
        final settled = await result!;
        expect(settled.reason, PopupReason.imperative);
        expect(settled.source, ChangeSource.programmatic);
        expect(settled.value, 'saved');
        // The payload stays while the popup animates out.
        expect(c.payload, {'row': 3});
      },
    );

    test('a canceled open resolves at once', () {
      // Dart reports a vetoed opening synchronously as a null result.
      final c = PopoverController<void, void>(onOpenChange: (e) => e.cancel());
      expect(c.open(), isNull);
      expect(c.isOpen, isFalse);
    });

    test('setOpen and toggle pass their reason', () {
      final reasons = <PopupReason>[];
      final c = PopoverController<void, void>(
        onOpenChange: (e) => reasons.add(e.reason),
      );
      c.open(reason: PopupReason.imperative);
      c.press();
      expect(reasons, [PopupReason.imperative, PopupReason.triggerPress]);
    });

    test(
      'several triggers: only the one that opened the popup is expanded',
      () {
        // Renderers expand a popover trigger when it is the activeTrigger.
        final c = PopoverController<String, void>();
        c.pressFrom('b', payload: 'row b');
        expect(c.isOpen, isTrue);
        expect(c.activeTrigger, 'b');
        expect(c.activeTrigger == 'a', isFalse);
        expect(c.payload, 'row b');
      },
    );
  });

  group('positioning', () {
    const viewport = (x: 0.0, y: 0.0, width: 1000.0, height: 800.0);
    const anchor = (x: 400.0, y: 300.0, width: 100.0, height: 40.0);
    PopupPlacement place(
      AnchorBox anchor, {
      PopupSide side = PopupSide.bottom,
      PopupAlign align = PopupAlign.center,
      bool rtl = false,
    }) => placePopup(
      anchor,
      width: 200,
      height: 100,
      viewport: viewport,
      side: side,
      align: align,
      gap: 0,
      padding: 8,
      rtl: rtl,
    );

    test('logical sides follow the reading direction', () {
      expect(PopupSide.start.physical(false), PopupSide.left);
      expect(PopupSide.end.physical(true), PopupSide.left);
      expect(place(anchor, side: PopupSide.end).side, PopupSide.right);
      expect(
        place(anchor, side: PopupSide.end, rtl: true).side,
        PopupSide.left,
      );
    });

    test('a point is a zero-size anchor', () {
      final placed = place((
        x: 100,
        y: 100,
        width: 0,
        height: 0,
      ), align: PopupAlign.start);
      expect((placed.x, placed.y, placed.side), (100, 100, PopupSide.bottom));
    });
  });

  group('tab lists', () {
    test('scroll only as far as it takes to show the selected tab', () {
      expect(scrollToShow(0, 300, 100, 80), 0);
      expect(scrollToShow(0, 300, 280, 80), 60);
      expect(scrollToShow(200, 300, 100, 80), 100);
    });
  });
  group('controlled and uncontrolled warnings', () {
    final thing =
        PrimitiveDefinition<
          ({String? value, String? defaultValue}),
          String,
          Object?,
          Object?
        >(
          name: 'thing',
          schema: const PrimitiveSchema({}, {}),
          controlled: (options) => {
            'value': (options.value, options.defaultValue),
          },
          initial: (options) => options.defaultValue ?? '',
          api: (_) => null,
          parts: (_, _) => null,
        );

    List<String> warnings(void Function() run) {
      final lines = <String>[];
      runZoned(
        run,
        zoneSpecification: ZoneSpecification(
          print: (_, _, _, line) => lines.add(line),
        ),
      );
      return lines;
    }

    test('warn once when both a value and a default value are passed', () {
      final lines = warnings(() {
        final instance = thing.create((value: 'x', defaultValue: 'y'));
        instance.updateOptions((value: 'x', defaultValue: 'y'));
      });
      expect(lines, hasLength(1));
      expect(lines.single, contains('`value` and `defaultValue`. Pass one.'));
    });

    test('warn once when a controlled value becomes undefined', () {
      final lines = warnings(() {
        final instance = thing.create((value: 'x', defaultValue: null));
        instance.updateOptions((value: null, defaultValue: null));
        instance.updateOptions((value: 'x', defaultValue: null));
        instance.updateOptions((value: null, defaultValue: null));
      });
      expect(lines, hasLength(1));
      expect(lines.single, contains('stopped controlling `value`'));
    });

    test(
      'stay quiet for a value that arrives later, like a bound variable that starts empty',
      () {
        final lines = warnings(() {
          final instance = thing.create((value: null, defaultValue: null));
          instance.updateOptions((value: 'x', defaultValue: null));
          instance.updateOptions((value: 'y', defaultValue: null));
        });
        expect(lines, isEmpty);
      },
    );

    test('stay quiet for a value that stays controlled', () {
      final lines = warnings(() {
        final instance = thing.create((value: 'x', defaultValue: null));
        instance.updateOptions((value: 'y', defaultValue: null));
      });
      expect(lines, isEmpty);
    });

    test(
      "stay quiet for a form control's value and the default a reset returns to",
      () {
        // A form control pairs its value with the default a reset returns
        // to, so it leaves the value out of `controlled`; other keys, like
        // `open`, still warn.
        final field =
            PrimitiveDefinition<
              ({
                String? value,
                String? defaultValue,
                bool? open,
                bool? defaultOpen,
                String? form,
              }),
              String,
              Object?,
              Object?
            >(
              name: 'field-thing',
              schema: const PrimitiveSchema({}, {}),
              controlled: (options) => {
                'open': (options.open, options.defaultOpen),
              },
              initial: (options) => options.defaultValue ?? '',
              api: (_) => null,
              parts: (_, _) => null,
            );
        final quiet = warnings(() {
          field.create((
            value: 'x',
            defaultValue: 'y',
            open: null,
            defaultOpen: null,
            form: null,
          ));
          checkboxPrimitive.create(
            const SdkCheckboxOptions.declarative(
              checked: CheckState.unchecked,
              defaultChecked: CheckState.checked,
            ),
          );
        });
        expect(quiet, isEmpty);
        final lines = warnings(
          () => field.create((
            value: null,
            defaultValue: null,
            open: true,
            defaultOpen: false,
            form: null,
          )),
        );
        expect(lines, hasLength(1));
        expect(lines.single, contains('`open` and `defaultOpen`. Pass one.'));
      },
    );

    test('tabs warn when given both a value and a default value', () {
      final lines = warnings(
        () => tabsPrimitive.create(
          const SdkTabsOptions.declarative(value: 'a', defaultValue: 'b'),
        ),
      );
      expect(lines.single, contains('tabs: got `value` and `defaultValue`'));
    });
  });
}
