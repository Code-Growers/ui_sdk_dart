@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

/// Ports of the upstream dialog spec "a nested dialog mounted open with its
/// parent opens above it" with and without a trigger and containers, and the
/// drawer spec "a drawer opened from inside another, without a trigger, marks
/// both". Jaspr finds a dialog's parent through the component tree, so where a
/// container takes either one in the page doesn't change the nesting.
web.HTMLElement _el(String id) =>
    web.document.getElementById(id)! as web.HTMLElement;

Future<void> _settle() async {
  for (var i = 0; i < 4; i++) {
    await pumpEventQueue();
    await Future<void>.delayed(const Duration(milliseconds: 16));
  }
}

void main() {
  for (final (name, triggered, nestedContainer, parentContainer) in [
    ('', true, false, false),
    (', without a trigger', false, false, false),
    (', without a trigger, in a container', false, true, false),
    (', without a trigger, inside a parent in a container', false, false, true),
    (', without a trigger, both in a container', false, true, true),
  ]) {
    testClient(
      'a nested dialog mounted open with its parent opens above it$name',
      (tester) async {
        final parent = DialogController<void, void>(initialOpen: true);
        final child = DialogController<void, void>(initialOpen: true);
        tester.pumpComponent(
          div([
            div(id: 'portal-root', []),
            SdkDialog<void, void>(
              id: 'parent',
              title: 'Settings',
              trigger: 'Settings',
              controller: parent,
              container: parentContainer ? '#portal-root' : null,
              content: (_) => div([
                div(id: 'inner-root', []),
                SdkDialog<void, void>(
                  id: 'child',
                  title: 'Advanced settings',
                  trigger: triggered ? 'Advanced' : null,
                  controller: child,
                  container: nestedContainer ? '#portal-root' : null,
                  content: (_) => button(id: 'done', [.text('Done')]),
                ),
              ]),
            ),
          ]),
        );
        await _settle();
        final outer = _el('parent'), inner = _el('child');
        final portal = _el('portal-root');
        expect(portal.contains(inner), nestedContainer || parentContainer);
        expect(portal.contains(outer), parentContainer);
        expect((inner as web.HTMLDialogElement).open, isTrue);
        expect(outer.hasAttribute('data-nested-open'), isTrue);
        expect(inner.hasAttribute('data-nested'), isTrue);
        expect(inner.contains(web.document.activeElement), isTrue);
        final box = inner.getBoundingClientRect();
        final hit = web.document.elementFromPoint(
          box.left + box.width / 2,
          box.top + box.height / 2,
        );
        expect(hit != null && inner.contains(hit), isTrue, reason: 'on top');
        web.document.activeElement!.dispatchEvent(
          web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(
              key: 'Escape',
              bubbles: true,
              cancelable: true,
            ),
          ),
        );
        await _settle();
        expect(child.isOpen, isFalse);
        expect(parent.isOpen, isTrue);
        expect(outer.hasAttribute('data-nested-open'), isFalse);
      },
    );
  }

  for (final (name, triggered) in [
    ('', true),
    (', without a trigger,', false),
  ]) {
    testClient('a drawer opened from inside another$name marks both', (
      tester,
    ) async {
      final outer = DrawerController<void, void>(modal: false);
      final inner = DrawerController<void, void>(modal: false);
      tester.pumpComponent(
        SdkDrawer<void, void>(
          id: 'outer',
          title: 'Files',
          trigger: 'Files',
          controller: outer,
          content: (_) => div([
            if (!triggered)
              button(id: 'more', onClick: () => inner.open(), [
                .text('More options'),
              ]),
            SdkDrawer<void, void>(
              id: 'inner',
              title: 'More options',
              trigger: triggered ? 'More options' : null,
              controller: inner,
              content: (_) => span([.text('Options')]),
            ),
          ]),
        ),
      );
      outer.open();
      await _settle();
      if (triggered) {
        _el('inner-trigger').click();
      } else {
        _el('more').click();
      }
      await _settle();
      expect(inner.isOpen, isTrue);
      expect(_el('inner').hasAttribute('data-nested'), isTrue);
      expect(_el('outer').hasAttribute('data-nested-open'), isTrue);
      inner.close();
      await _settle();
      expect(_el('outer').hasAttribute('data-nested-open'), isFalse);
    });
  }
}
