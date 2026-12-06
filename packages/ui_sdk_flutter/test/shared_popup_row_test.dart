import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

// A popup the rows share is on the row it opened from while open, and on no
// row while closed, so a step naming a row never reaches a popup another row
// opened (upstream df2999f, agent-shared-dialog-row.test.tsx).
void main() {
  Widget page(ObservationRegistry registry, List<Widget> children) =>
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => SdkObservationScope(
            registry: registry,
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: children),
            ),
          ),
        ),
      );

  Future<AgentStatus> close(ObservationRegistry registry, String row) async =>
      (await registry.act([
        AgentStep(row, 'setOpen', [false]),
      ])).status;

  for (final alert in [false, true]) {
    final name = alert ? 'alert-dialog' : 'drawer';
    testWidgets(
      'a shared $name is on the row it opened from, and on none while closed',
      (tester) async {
        final registry = ObservationRegistry();
        final controller = alert
            ? DialogController<String, void>(alert: true)
            : DrawerController<String, void>();
        Widget row(String file) => SdkObservationRow(
          label: file,
          child: SdkDialogTrigger(
            label: 'Delete $file',
            payload: file,
            controller: controller,
          ),
        );
        await tester.pumpWidget(
          page(registry, [
            row('Report.pdf'),
            row('Assets.zip'),
            if (controller case final DrawerController<String, void> c)
              SdkDrawer(
                title: 'Delete file',
                controller: c,
                content: (file) => Text('Delete $file?'),
              )
            else
              SdkDialog(
                title: 'Delete file',
                controller: controller,
                modal: false,
                content: (file) => Text('Delete $file?'),
              ),
          ]),
        );
        await tester.pumpAndSettle();
        AgentComponent popup() => registry.snapshot(component: name).single;
        expect(popup().row, isNull);
        await tester.tap(find.text('Delete Assets.zip'));
        await tester.pumpAndSettle();
        expect(controller.isOpen, isTrue);
        expect(popup().row, 'Assets.zip');
        expect(await close(registry, 'Report.pdf'), AgentStatus.unavailable);
        expect(controller.isOpen, isTrue);
        expect(await close(registry, 'Assets.zip'), AgentStatus.completed);
        await tester.pumpAndSettle();
        expect(popup().row, isNull);
      },
    );
  }

  for (final tooltip in [true, false]) {
    final name = tooltip ? 'tooltip' : 'hover-card';
    testWidgets(
      'a shared $name is on the row it opened from, and on none while closed',
      (tester) async {
        final registry = ObservationRegistry();
        final PopoverController<String, String> c = tooltip
            ? TooltipController<String>(delay: Duration.zero)
            : HoverCardController<String>(delay: Duration.zero);
        await tester.pumpWidget(
          page(registry, [
            SdkObservationRow(
              label: 'Report.pdf',
              child: c is TooltipController<String>
                  ? SdkTooltip(
                      controller: c,
                      trigger: 'Report info',
                      message: 'File details',
                      payload: 'report',
                    )
                  : SdkHoverCard(
                      controller: c as HoverCardController<String>,
                      trigger: 'Report info',
                      href: '#report',
                      payload: 'report',
                      content: (file) => Text('Owner of $file'),
                    ),
            ),
            const SizedBox(height: 80),
            SdkObservationRow(
              label: 'Assets.zip',
              child: SdkPopoverTrigger(
                controller: c,
                payload: 'assets',
                child: const Text('Assets info'),
              ),
            ),
          ]),
        );
        await tester.pumpAndSettle();
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        Future<void> hover(String label) async {
          await mouse.moveTo(tester.getCenter(find.text(label)));
          await tester.pumpAndSettle();
        }

        AgentComponent popup() => registry.snapshot(component: name).single;
        expect(popup().row, isNull);
        await hover('Assets info');
        expect(c.isOpen, isTrue);
        expect(c.payload, 'assets');
        expect(popup().row, 'Assets.zip');
        if (!tooltip) {
          expect(await close(registry, 'Report.pdf'), AgentStatus.unavailable);
          expect(c.isOpen, isTrue);
        }
        await mouse.moveTo(Offset.zero);
        c.close();
        await tester.pumpAndSettle();
        expect(popup().row, isNull);
        await hover('Report info');
        expect(c.isOpen, isTrue);
        expect(popup().row, 'Report.pdf');
        await mouse.removePointer();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );
  }
}
