import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'a nested hover card preserves its ancestor and a hovered sibling dismisses both',
    (tester) async {
      HoverCardController<void> card() => HoverCardController(
        delay: Duration.zero,
        closeDelay: const Duration(seconds: 5),
      );
      final parent = card(), child = card(), peer = card();
      Widget view(
        String name,
        HoverCardController<void> controller,
        Widget child,
      ) => SdkHoverCard(
        controller: controller,
        trigger: name,
        href: '#$name',
        content: (_) => child,
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  view(
                    'Parent',
                    parent,
                    view('Nested', child, const Text('Preview')),
                  ),
                  const SizedBox(width: 100),
                  view('Peer', peer, const Text('Peer preview')),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      Future<void> hover(String label) async {
        await mouse.moveTo(tester.getCenter(find.text(label)));
        await tester.pumpAndSettle();
      }

      await hover('Parent');
      await hover('Nested');
      expect(parent.isOpen && child.isOpen, isTrue);
      await hover('Peer');
      expect(parent.isOpen, isFalse);
      expect(child.isOpen, isFalse);
      expect(peer.isOpen, isTrue);
      await mouse.removePointer();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'pointer travel between tooltips observes group boundaries and cancels abandoned opens',
    (tester) async {
      final group = TooltipGroup();
      final initial = TooltipController<void>(group: group, initialOpen: true);
      final neighbor = TooltipController<void>(
        group: group,
        delay: const Duration(seconds: 2),
      );
      final separate = TooltipController<void>(
        group: TooltipGroup(),
        delay: const Duration(seconds: 2),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (name, controller) in [
                    ('First', initial),
                    ('Next', neighbor),
                    ('Separate', separate),
                  ])
                    SdkTooltip(
                      trigger: name,
                      message: 'Hint $name',
                      controller: controller,
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      await mouse.moveTo(tester.getCenter(find.text('Next')));
      await tester.pump();
      expect(initial.isOpen, isFalse);
      expect(neighbor.isOpen, isTrue);
      expect(neighbor.instant, isTrue);
      await mouse.moveTo(tester.getCenter(find.text('Separate')));
      await tester.pump(const Duration(seconds: 1));
      expect(separate.isOpen, isFalse);
      await mouse.moveTo(Offset.zero);
      await tester.pump(const Duration(seconds: 2));
      expect(separate.isOpen, isFalse);
      await mouse.moveTo(tester.getCenter(find.text('Separate')));
      await tester.pump(const Duration(seconds: 2));
      expect(separate.isOpen, isTrue);
      expect(separate.instant, isFalse);
      await mouse.removePointer();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'external hover anchor opens its payload and preserves the link action',
    (tester) async {
      final c = HoverCardController<String>(delay: Duration.zero);
      var visited = false;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Column(
              children: [
                SdkHoverCard(
                  controller: c,
                  trigger: 'First',
                  href: '/first',
                  payload: 'one',
                  content: (value) => Text(value ?? ''),
                ),
                SdkPopoverTrigger(
                  controller: c,
                  href: '/second',
                  onActivate: () => visited = true,
                  payload: 'two',
                  child: const Text('Second'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      await mouse.moveTo(tester.getCenter(find.text('Second')));
      await tester.pumpAndSettle();
      expect(find.text('two'), findsOneWidget);
      await tester.tap(find.text('Second'));
      await tester.pumpAndSettle();
      expect(visited, true);
      expect(c.isOpen, false);
      await mouse.removePointer();
    },
  );
  testWidgets(
    'tooltip stays on trigger focus, Escape dismisses, touch activates',
    (tester) async {
      final tip = TooltipController<void>(
        toggleable: true,
        group: TooltipGroup(),
      );
      int presses = 0;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: SdkTooltip(
                controller: tip,
                trigger: 'Info',
                message: 'Details',
                onActivate: () => presses++,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(find.text('Details'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(tip.isOpen, isFalse);
      await tester.tap(find.text('Info'));
      await tester.pumpAndSettle();
      expect(presses, 1);
      expect(tip.isOpen, isTrue);
    },
  );
  testWidgets(
    "a trigger's ancestors don't hear the Escape that closes a tooltip",
    (tester) async {
      final tip = TooltipController<void>(group: TooltipGroup());
      var heard = 0;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Focus(
              canRequestFocus: false,
              onKeyEvent: (_, event) {
                if (event is KeyDownEvent &&
                    event.logicalKey == LogicalKeyboardKey.escape) {
                  heard++;
                }
                return KeyEventResult.ignored;
              },
              child: Center(
                child: SdkTooltip(
                  controller: tip,
                  trigger: 'Save',
                  message: 'Saves the draft',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(tip.isOpen, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect((tip.isOpen, heard), (false, 0));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      expect(heard, 1);
    },
  );
  testWidgets('hover opens link preview and pressing still navigates', (
    tester,
  ) async {
    final c = HoverCardController<String>(
      delay: const Duration(milliseconds: 100),
    );
    final visits = <String>[];
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Center(
            child: SdkHoverCard(
              controller: c,
              trigger: 'Trace',
              gap: 40,
              href: '/trace',
              onNavigate: visits.add,
              payload: 'Release',
              content: (p) => Text(p!),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    await mouse.moveTo(tester.getCenter(find.text('Trace')));
    await tester.pump(const Duration(milliseconds: 110));
    await tester.pumpAndSettle();
    expect(find.text('Release'), findsOneWidget);
    final from = tester.getCenter(find.text('Trace')),
        to = tester.getCenter(find.text('Release'));
    await mouse.moveTo(Offset.lerp(from, to, .4)!);
    await tester.pump(const Duration(milliseconds: 150));
    await mouse.moveTo(Offset.lerp(from, to, .7)!);
    await tester.pump(const Duration(milliseconds: 200));
    await mouse.moveTo(to);
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.isOpen, true);
    await tester.tap(find.text('Trace'));
    await tester.pumpAndSettle();
    expect(visits, ['/trace']);
    expect(c.isOpen, isFalse);
    await mouse.removePointer();
  });

  testWidgets(
    "a press on a tooltip's trigger closes the popover open beneath it",
    (tester) async {
      final popover = PopoverController<void, void>();
      final tip = TooltipController<void>(group: TooltipGroup());
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SdkPopover(
                  controller: popover,
                  label: 'Filters',
                  trigger: 'Filters',
                  content: (_) => const Text('Content'),
                ),
                SdkTooltip(controller: tip, trigger: 'Save', message: 'Saves'),
              ],
            ),
          ),
        ),
      );
      popover.open();
      await tester.pumpAndSettle();
      tip.open();
      await tester.pumpAndSettle();
      expect((popover.isOpen, tip.isOpen), (true, true));
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(popover.isOpen, isFalse);
    },
  );
}
