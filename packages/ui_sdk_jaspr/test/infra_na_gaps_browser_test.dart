@TestOn('browser')
library;

// Ports of upstream hidden-guard.test.ts and dev-events.test.ts.
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

web.Element? guard() => web.document.getElementById('ui-sdk-hidden');

void main() {
  group('hidden-guard', () {
    setUp(() => guard()?.remove());
    tearDown(() => guard()?.remove());

    testClient(
      'a kept, closed Collapsible panel writes the rule that keeps hidden parts hidden',
      (tester) async {
        tester.pumpComponent(
          SdkCollapsible(
            id: 'c',
            keepMounted: true,
            trigger: .text('Details'),
            content: .text('Body'),
          ),
        );
        await pumpEventQueue();
        expect(
          guard()?.textContent,
          contains('[data-slot][hidden]:not([hidden="until-found"])'),
        );
        expect(guard()?.textContent, contains('display: none !important'));
        // Author CSS that sets display doesn't show the kept panel.
        final css = web.document.createElement('style')
          ..textContent = '#c { display: block }';
        web.document.head!.append(css);
        addTearDown(() => css.remove());
        final panel = web.document.getElementById('c')!;
        expect(panel.hasAttribute('hidden'), isTrue);
        expect(web.window.getComputedStyle(panel).display, 'none');
      },
    );

    testClient('an inactive, kept Tabs panel writes the rule', (tester) async {
      tester.pumpComponent(
        SdkTabs(
          id: 't',
          label: 'Tabs',
          controller: TabsController(['a', 'b'], initial: 'a'),
          tabLabel: (value) => value,
          panel: (value) => .text('Panel $value'),
        ),
      );
      await pumpEventQueue();
      expect(guard(), isNotNull);
    });

    testClient('a part that never renders hidden writes no rule', (
      tester,
    ) async {
      tester.pumpComponent(
        SdkCollapsible(
          id: 'c',
          defaultOpen: true,
          trigger: .text('Details'),
          content: .text('Body'),
        ),
      );
      await pumpEventQueue();
      expect(guard(), isNull);
    });
  });

  group('dev-events', () {
    late List<String> warnings;
    setUp(() {
      installDevEventChecks();
      SdkDevtools.reset();
      warnings = [];
      SdkDevtools.output = warnings.add;
    });
    tearDown(() {
      SdkDevtools.output = null;
      SdkDevtools.reset();
    });

    test(
      'checks link-press, collapse, timeout and resize against the vocabulary',
      () {
        void check(String reason, web.Event? event) =>
            SdkDevtools.checkEvent(reason, event, component: 'test');
        check('link-press', web.MouseEvent('click'));
        check('collapse', web.KeyboardEvent('keydown'));
        check('timeout', null);
        check('resize', null);
        expect(warnings, isEmpty);
        check('link-press', web.FocusEvent('blur'));
        check('collapse', web.FocusEvent('blur'));
        check('timeout', web.Event('timeout'));
        check('resize', web.Event('resize'));
        expect(warnings, [
          contains('reported `link-press` with a FocusEvent'),
          contains('reported `collapse` with a FocusEvent'),
          contains('reported `timeout`'),
          contains('reported `resize`'),
        ]);
      },
    );

    test('admits a window blur that is a plain Event, as Chrome sends it', () {
      SdkDevtools.checkEvent(
        'window-blur',
        web.Event('blur'),
        component: 'test',
      );
      expect(warnings, isEmpty);
    });
  });
}
