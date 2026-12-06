import 'input_event.dart' show isKeyEvent;

import 'package:jaspr/jaspr.dart';
import 'package:universal_web/web.dart' as web;

import 'input_source.dart';

/// Builds the trigger shared by Collapsible and Accordion. Native buttons and
/// links handle their own keys. Other elements activate on keydown.
Component disclosureTrigger({
  Key? key,
  String? id,
  required String tag,
  required Map<String, String> attributes,
  required bool disabled,
  required void Function(web.Event) press,
  required Component child,
}) {
  final name = tag.toLowerCase();
  final native = name == 'button';
  final link = name == 'a' && attributes.containsKey('href');
  return Component.element(
    key: key,
    id: id,
    tag: name,
    attributes: {
      if (native) 'type': 'button' else 'role': 'button',
      if (!native && !link) 'tabindex': '0',
      ...attributes,
    },
    events: {
      if (!native)
        'keydown': (event) {
          final node = event.currentTarget as web.HTMLElement;
          if (!isKeyEvent(event)) return;
          final key = (event as web.KeyboardEvent).key;
          if (event.target != node || (key != 'Enter' && key != ' ')) return;
          if (node.matches('a[href]') &&
              (key != ' ' || node.getAttribute('role') != 'button')) {
            return;
          }
          event.preventDefault();
          InputSource.run(event, () => node.click());
        },
      'click': (event) {
        if (disabled) {
          event.preventDefault();
          return;
        }
        final node = event.currentTarget as web.HTMLElement;
        if (node.ownerDocument?.activeElement != node) {
          node.focus(
            web.FocusOptions(preventScroll: true, focusVisible: false),
          );
        }
        InputSource.run(event, () => press(event));
      },
    },
    children: [child],
  );
}
