@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

// A popup the rows share is on the row it opened from while open, and on no
// row while closed, so a step naming a row never reaches a popup another row
// opened (upstream df2999f, agent-shared-dialog-row.test.tsx).
void main() {
  Future<void> press(String id) async {
    (web.document.getElementById(id)! as web.HTMLElement).click();
    await pumpEventQueue();
  }

  Future<void> enter(String id) async {
    web.document
        .getElementById(id)!
        .dispatchEvent(
          web.PointerEvent(
            'pointerenter',
            web.PointerEventInit(pointerType: 'mouse'),
          ),
        );
    await pumpEventQueue();
  }

  Future<AgentStatus> close(ObservationRegistry registry, String row) async =>
      (await registry.act([
        AgentStep(row, 'setOpen', [false]),
      ])).status;

  for (final alert in [false, true]) {
    final name = alert ? 'alert-dialog' : 'drawer';
    testClient(
      'a shared $name is on the row it opened from, and on none while closed',
      (tester) async {
        final registry = ObservationRegistry();
        final controller = alert
            ? DialogController<String, void>(alert: true)
            : DrawerController<String, void>();
        Component row(String id, String file) => li([
          span([.text(file)]),
          SdkDialogTrigger(
            id: id,
            dialogId: 'delete',
            label: 'Delete',
            controller: controller,
            payload: file,
          ),
        ]);
        tester.pumpComponent(
          SdkObservationScope(
            registry: registry,
            child: div([
              ul([row('report', 'Report.pdf'), row('assets', 'Assets.zip')]),
              if (controller case final DrawerController<String, void> c)
                SdkDrawer(
                  id: 'delete',
                  title: 'Delete file',
                  controller: c,
                  content: (file) => .text('Delete $file?'),
                )
              else
                SdkDialog(
                  id: 'delete',
                  title: 'Delete file',
                  controller: controller,
                  modal: false,
                  content: (file) => .text('Delete $file?'),
                ),
            ]),
          ),
        );
        await pumpEventQueue();
        AgentComponent popup() => registry.snapshot(component: name).single;
        expect(popup().row, isNull);
        await press('assets');
        expect(controller.isOpen, isTrue);
        expect(popup().row, 'Assets.zip');
        expect(await close(registry, 'Report.pdf'), AgentStatus.unavailable);
        expect(controller.isOpen, isTrue);
        expect(await close(registry, 'Assets.zip'), AgentStatus.completed);
        await pumpEventQueue();
        expect(popup().row, isNull);
      },
    );
  }

  testClient(
    'a shared tooltip is on the row it opened from, and on none while closed',
    (tester) async {
      final registry = ObservationRegistry();
      final c = TooltipController<String>(delay: Duration.zero);
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: ul([
            li([
              .text('Report.pdf'),
              SdkTooltip(
                id: 'tip',
                trigger: 'Info',
                message: 'File details',
                controller: c,
                payload: 'report',
              ),
            ]),
            li([
              .text('Assets.zip'),
              SdkPopoverTrigger(
                id: 'assets',
                popoverId: 'tip',
                controller: c,
                payload: 'assets',
                child: .text('Info'),
              ),
            ]),
          ]),
        ),
      );
      await pumpEventQueue();
      AgentComponent tip() => registry.snapshot(component: 'tooltip').single;
      expect(tip().row, isNull);
      await enter('assets');
      expect(c.isOpen, isTrue);
      expect(c.payload, 'assets');
      expect(tip().row, 'Assets.zip');
      expect(registry.snapshot(query: 'Report.pdf'), isEmpty);
      c.close();
      await pumpEventQueue();
      expect(tip().row, isNull);
      await enter('tip-trigger');
      expect(c.isOpen, isTrue);
      expect(tip().row, 'Report.pdf');
    },
  );

  testClient(
    'a shared hover card is on the row it opened from, and on none while closed',
    (tester) async {
      final registry = ObservationRegistry();
      final c = HoverCardController<String>(delay: Duration.zero);
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: ul([
            li([
              .text('Report.pdf'),
              SdkHoverCard(
                id: 'card',
                trigger: 'Owner',
                href: '#report',
                controller: c,
                payload: 'report',
                content: (value) => .text('Owner of $value'),
              ),
            ]),
            li([
              .text('Assets.zip'),
              SdkPopoverTrigger(
                id: 'assets',
                popoverId: 'card',
                href: '#assets',
                controller: c,
                payload: 'assets',
                child: .text('Owner'),
              ),
            ]),
          ]),
        ),
      );
      await pumpEventQueue();
      AgentComponent card() =>
          registry.snapshot(component: 'hover-card').single;
      expect(card().row, isNull);
      await enter('assets');
      expect(c.isOpen, isTrue);
      expect(card().row, 'Assets.zip');
      expect(await close(registry, 'Report.pdf'), AgentStatus.unavailable);
      expect(c.isOpen, isTrue);
      expect(await close(registry, 'Assets.zip'), AgentStatus.completed);
      await pumpEventQueue();
      expect(card().row, isNull);
    },
  );
}
