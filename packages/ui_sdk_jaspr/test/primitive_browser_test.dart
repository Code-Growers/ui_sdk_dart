@TestOn('browser')
library;

import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

class _Trigger extends StatelessComponent {
  const _Trigger(this.bind);
  final void Function()? Function(web.Element) bind;
  @override
  Component build(BuildContext context) {
    final root = togglePrimitive.of(context).parts.root.resolve(null);
    return SdkDomPart(
      slot: 'trigger',
      tag: 'button',
      id: 'part',
      bind: bind,
      attributes: {'aria-pressed': '${root.pressed}'},
      events: {'click': (_) => root.press()},
    );
  }
}

void main() {
  testClient(
    'separately composed slot props follow nearest groups and explicit overrides',
    (tester) async {
      final def = PrimitiveDefinition<int, int, int, int>(
        name: 'select',
        initial: (o) => o,
        api: (ctx) => 0,
        parts: (ctx, api) => 0,
      );
      SdkPrimitivePart part(String id, {bool override = false}) =>
          SdkPrimitivePart(
            slot: 'group',
            attributes: {'id': id},
            builder: (_) => SdkPrimitivePart(
              slot: 'group-label',
              properties: {if (override) 'group': 'override'},
              builder: (props) => Component.element(
                tag: 'span',
                id: id,
                children: [Component.text('${props['group']}')],
              ),
            ),
          );
      tester.pumpComponent(
        SdkPrimitive(
          definition: def,
          options: 0,
          builder: (_) => Component.element(
            tag: 'div',
            children: [part('a'), part('b', override: true)],
          ),
        ),
      );
      await pumpEventQueue();
      expect(web.document.getElementById('a')!.textContent, 'a');
      expect(web.document.getElementById('b')!.textContent, 'override');
    },
  );
  testClient(
    'a separately composed part reads the live scope and releases its DOM binding',
    (tester) async {
      int mounts = 0, releases = 0;
      final trigger = _Trigger((el) {
        mounts++;
        expect(el.getAttribute('data-slot'), 'trigger');
        return () {
          releases++;
        };
      });
      var hide = false;
      tester.pumpComponent(
        SdkPrimitive(
          definition: togglePrimitive,
          options: const ToggleOptions(),
          builder: (_) => hide ? const Component.element(tag: 'div') : trigger,
        ),
      );
      await pumpEventQueue();
      final button =
          web.document.getElementById('part') as web.HTMLButtonElement;
      expect(button.getAttribute('aria-pressed'), 'false');
      button.click();
      await pumpEventQueue();
      expect(button.getAttribute('aria-pressed'), 'true');
      expect(mounts, 1);
      hide = true;
      button.click();
      await pumpEventQueue();
      expect(releases, 1);
    },
  );
}
