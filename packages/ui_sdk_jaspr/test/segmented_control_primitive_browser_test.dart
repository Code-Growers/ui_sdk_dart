@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

/// An authored segment with its hidden form input.
class _Segment extends StatelessComponent {
  const _Segment(this.value);
  final String value;
  @override
  Component build(BuildContext context) {
    final parts = segmentedControlPrimitive.of(context).parts;
    final view = parts.item.resolve(value);
    final input = parts.input.resolve(value);
    return span([
      SdkPrimitivePart(
        slot: 'item',
        properties: {'value': value},
        builder: (_) => button(
          id: value,
          attributes: {
            'type': 'button',
            'role': 'radio',
            'aria-checked': '${view.checked}',
            'tabindex': view.tabStop ? '0' : '-1',
          },
          events: {
            'click': (event) => view.press(event),
            'keydown': (event) {
              final e = event as web.KeyboardEvent;
              if (view.navigate(e.key)) e.preventDefault();
            },
          },
          [Component.text(value)],
        ),
      ),
      SdkPrimitivePart(
        slot: 'input',
        properties: {'value': value},
        builder: (_) => Component.element(
          tag: 'input',
          id: '$value-input',
          attributes: {
            'type': 'radio',
            'hidden': '',
            'value': input.value,
            if (input.name case final name?) 'name': name,
            if (input.checked) 'checked': '',
            if (input.disabled) 'disabled': '',
          },
        ),
      ),
    ]);
  }
}

void main() {
  testClient('typed segments share focus order with authored toolbar buttons', (
    tester,
  ) async {
    tester.pumpComponent(
      SdkPrimitive(
        definition: toolbarPrimitive,
        options: const SdkToolbarOptions.declarative(),
        builder: (toolbar) {
          Component item(String id) => SdkPrimitivePart(
            slot: 'button',
            properties: {'id': id},
            builder: (_) {
              final view = toolbar.parts.button.resolve(id);
              return button(
                id: id,
                attributes: {'tabindex': view.tabStop ? '0' : '-1'},
                events: {
                  'focus': (_) => view.didFocus(),
                  'keydown': (event) {
                    if (view.navigate((event as web.KeyboardEvent).key)) {
                      event.preventDefault();
                    }
                  },
                },
                [.text(id)],
              );
            },
          );
          return div([
            item('before'),
            SdkPrimitive(
              definition: segmentedControlPrimitive,
              options: SdkSegmentedControlOptions.declarative(
                defaultValue: 'list',
                toolbar: toolbar.api,
              ),
              builder: (_) => div(const [_Segment('list'), _Segment('grid')]),
            ),
            item('after'),
          ]);
        },
      ),
    );
    await pumpEventQueue();
    (web.document.getElementById('before') as web.HTMLElement).focus();
    for (final id in ['list', 'grid', 'after']) {
      web.document.activeElement!.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(
            key: 'ArrowRight',
            bubbles: true,
            cancelable: true,
          ),
        ),
      );
      await pumpEventQueue();
      expect(web.document.activeElement?.id, id);
    }
    expect(
      web.document.getElementById('list')?.getAttribute('aria-checked'),
      'true',
    );
  });

  testClient(
    'authored segments rove, submit, reset and follow their fieldset',
    (tester) async {
      late void Function(void Function()) update;
      var locked = false;
      final changes = <String?>[];
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return form(id: 'form', [
              fieldset(disabled: locked, [
                SdkPrimitive(
                  definition: segmentedControlPrimitive,
                  options: SdkSegmentedControlOptions.declarative(
                    defaultValue: 'list',
                    name: 'view',
                    onValueChange: (change) => changes.add(change.value),
                  ),
                  builder: (instance) {
                    final root = instance.parts.root.resolve(null);
                    return SdkDomPart(
                      slot: 'root',
                      tag: 'div',
                      id: 'root',
                      attributes: {
                        'role': 'radiogroup',
                        'aria-orientation': root.orientation.name,
                        if (root.disabled) 'aria-disabled': 'true',
                      },
                      children: const [
                        _Segment('list'),
                        _Segment('grid'),
                        _Segment('board'),
                      ],
                    );
                  },
                ),
              ]),
            ]);
          },
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      web.Element? active() => web.document.activeElement;
      void key(String key) => active()!.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
        ),
      );
      String? submitted() =>
          web.FormData(el('form') as web.HTMLFormElement).get('view')
              as String?;

      expect(el('root').getAttribute('aria-orientation'), 'horizontal');
      expect(submitted(), 'list');
      el('list').focus();
      key('ArrowRight');
      await pumpEventQueue();
      key('ArrowDown');
      await pumpEventQueue();
      expect(active(), el('board'));
      expect(changes, ['grid', 'board']);
      expect(submitted(), 'board');

      (el('form') as web.HTMLFormElement).reset();
      await pumpEventQueue();
      expect(submitted(), 'list');
      expect(el('list').getAttribute('aria-checked'), 'true');

      update(() => locked = true);
      await pumpEventQueue();
      expect(el('root').getAttribute('aria-disabled'), 'true');
      expect(el('list').getAttribute('tabindex'), '-1');
    },
  );
}
