@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

// Ports of upstream resizable-props.test.ts page-wide drag style cases.
String pageStyle() => [
  for (var i = 0; i < web.document.styleSheets.length; i++)
    if (web.document.styleSheets.item(i) case final web.CSSStyleSheet sheet)
      for (var j = 0; j < sheet.cssRules.length; j++)
        sheet.cssRules.item(j)!.cssText,
].join('\n');

class _Group extends StatefulComponent {
  const _Group(this.disabled);
  final _Toggle disabled;
  @override
  State<_Group> createState() => _GroupState();
}

class _Toggle {
  void Function()? listener;
  bool value = false;
  void set(bool v) {
    value = v;
    listener?.call();
  }
}

class _GroupState extends State<_Group> {
  late ResizableController c = make(false);
  ResizableController make(bool disabled) => ResizableController(
    const [ResizablePanel('a'), ResizablePanel('b')],
    initial: [50, 50],
    disabled: disabled,
  );

  @override
  void initState() {
    super.initState();
    component.disabled.listener = () =>
        setState(() => c = make(component.disabled.value));
  }

  @override
  Component build(BuildContext context) => div(
    attributes: {'style': 'width:208px;display:flex'},
    [SdkResizable(id: 'g', controller: c, panelBuilder: (p) => .text(p.id))],
  );
}

void main() {
  Future<web.HTMLElement> handle() async {
    await pumpEventQueue();
    return web.document.querySelector('#g > [role=separator]')!
        as web.HTMLElement;
  }

  void send(
    web.Element target,
    String type,
    String pointerType,
    int x,
    int y,
  ) => target.dispatchEvent(
    web.PointerEvent(
      type,
      web.PointerEventInit(
        pointerId: 1,
        pointerType: pointerType,
        isPrimary: true,
        button: 0,
        buttons: type == 'pointerup' ? 0 : 1,
        clientX: x,
        clientY: y,
        bubbles: true,
        cancelable: true,
      ),
    ),
  );

  testClient(
    'a group disabled mid-drag gives the page back its cursor, text selection and iframes',
    (tester) async {
      final disabled = _Toggle();
      tester.pumpComponent(_Group(disabled));
      final h = await handle();
      final r = h.getBoundingClientRect();
      final x = r.left.round() + 1, y = r.top.round() + 1;
      send(h, 'pointerdown', 'mouse', x, y);
      expect(pageStyle(), contains('user-select'));
      expect(pageStyle(), contains('pointer-events'));
      expect(pageStyle(), contains('col-resize'));
      disabled.set(true);
      await pumpEventQueue();
      final now = web.document.querySelector('#g > [role=separator]')!;
      expect(now.getAttribute('aria-disabled'), 'true');
      expect(now.hasAttribute('data-dragging'), false);
      send(now, 'pointerup', 'mouse', x, y);
      expect(pageStyle(), isNot(contains('user-select')));
    },
  );

  testClient(
    "a touch drag resizes without writing the page's cursor and selection styles",
    (tester) async {
      final c = ResizableController(
        const [ResizablePanel('a'), ResizablePanel('b')],
        initial: [50, 50],
      );
      tester.pumpComponent(
        div(
          attributes: {'style': 'width:208px;display:flex'},
          [
            SdkResizable(
              id: 'g',
              controller: c,
              panelBuilder: (p) => .text(p.id),
            ),
          ],
        ),
      );
      final h = await handle();
      final r = h.getBoundingClientRect();
      final x = r.left.round() + 1, y = r.top.round() + 1;
      send(h, 'pointerdown', 'touch', x, y);
      expect(c.dragging, 0);
      expect(pageStyle(), isNot(contains('resize')));
      send(h, 'pointermove', 'touch', x + 20, y);
      await pumpEventQueue();
      expect(c.layout.first, greaterThan(50));
      expect(pageStyle(), isNot(contains('user-select')));
      send(h, 'pointerup', 'touch', x + 20, y);
      expect(c.dragging, isNull);
      expect(pageStyle(), isNot(contains('resize')));
    },
  );
}
