import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

/// An authored trigger part in the popup's tap group.
Widget _trigger(PopoverParts parts, String id, FocusNode node) {
  final props = PopoverTriggerProps(id);
  return SdkPrimitivePart(
    slot: 'trigger',
    properties: {'id': id},
    builder: (_) {
      final view = parts.trigger.resolve(props);
      return TapRegion(
        groupId: view.group,
        child: MouseRegion(
          onEnter: (_) => parts.trigger.resolve(props).enter(),
          onExit: (_) => parts.trigger.resolve(props).leave(),
          child: Focus(
            focusNode: node,
            child: GestureDetector(
              onTap: () => parts.trigger.resolve(props).press(),
              child: Text('$id ${view.open ? 'open' : 'closed'}'),
            ),
          ),
        ),
      );
    },
  );
}

Widget _app(Widget child) => WidgetsApp(
  color: const Color(0xffffffff),
  onGenerateRoute: (_) => PageRouteBuilder<void>(
    pageBuilder: (_, _, _) => Align(alignment: Alignment.topLeft, child: child),
  ),
);

void main() {
  testWidgets('an authored popover anchors below its trigger and toggles', (
    tester,
  ) async {
    final node = FocusNode();
    await tester.pumpWidget(
      _app(
        SdkPrimitive(
          definition: popoverPrimitive,
          options: const SdkPopoverOptions.declarative(id: 'menu'),
          builder: (instance) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _trigger(instance.parts, 'pick', node),
              SdkPopoverPart(
                label: 'Options',
                child: SdkPrimitivePart(
                  slot: 'close',
                  builder: (_) => GestureDetector(
                    onTap: instance.parts.close.resolve(null).press,
                    child: const Text('Panel close'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Panel close'), findsNothing);
    node.requestFocus();
    await tester.pump();
    await tester.tap(find.text('pick closed'));
    await tester.pumpAndSettle();
    expect(find.text('pick open'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Panel close')).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(find.text('pick open')).dy),
      reason: 'The panel sits below the authored trigger.',
    );

    // The trigger belongs to the popup's tap group, so a press toggles it.
    await tester.tap(find.text('pick open'));
    await tester.pumpAndSettle();
    expect(find.text('Panel close'), findsNothing);
    expect(find.text('pick closed'), findsOneWidget);

    await tester.tap(find.text('pick closed'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Panel close'));
    await tester.pumpAndSettle();
    expect(find.text('Panel close'), findsNothing);
    expect(node.hasPrimaryFocus, isTrue, reason: 'Focus returns.');
  });

  testWidgets('an authored tooltip opens when its trigger is hovered', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        SdkPrimitive(
          definition: tooltipPrimitive,
          options: const SdkPopoverOptions.declarative(
            id: 'tip',
            delay: Duration.zero,
          ),
          builder: (instance) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _trigger(instance.parts, 'save', FocusNode()),
              const SdkPopoverPart(
                label: 'Save the file',
                child: Text('Save the file'),
              ),
            ],
          ),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(500, 500));
    await mouse.moveTo(tester.getCenter(find.text('save closed')));
    await tester.pumpAndSettle();
    expect(find.text('Save the file'), findsOneWidget);
    await mouse.moveTo(const Offset(500, 500));
    await tester.pumpAndSettle();
    expect(find.text('Save the file'), findsNothing);
  });

  testWidgets('an authored hover card opens on hover and ignores presses', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        SdkPrimitive(
          definition: hoverCardPrimitive,
          options: const SdkPopoverOptions.declarative(
            id: 'card',
            delay: Duration.zero,
            closeDelay: Duration.zero,
          ),
          builder: (instance) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _trigger(instance.parts, 'profile', FocusNode()),
              const SdkPopoverPart(child: Text('Profile card')),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('profile closed'));
    await tester.pumpAndSettle();
    expect(find.text('Profile card'), findsNothing);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(500, 500));
    await mouse.moveTo(tester.getCenter(find.text('profile closed')));
    await tester.pumpAndSettle();
    expect(find.text('Profile card'), findsOneWidget);
  });
}
