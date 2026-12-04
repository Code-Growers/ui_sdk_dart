import 'package:jaspr/client.dart';
import 'package:jaspr/dom.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

// Veto the first search in each component so the browser must find it again.
void main() {
  var accordionRequests = 0, collapsibleRequests = 0;
  final root = web.document.documentElement!;
  final sections = AccordionController(
    ['data', 'other'],
    disabledItems: {'data'},
    onItemChange: (item, change) {
      final native = change.event as web.Event;
      root.setAttribute(
        'data-accordion-item-cause',
        '$item:${native.type}:${native.isTrusted}:${change.source.name}',
      );
    },
    onChange: (event) {
      root.setAttribute(
        'data-accordion-request',
        '${++accordionRequests}-${event.reason.name}',
      );
      final native = event.event as web.Event;
      root.setAttribute(
        'data-accordion-cause',
        '${native.type}:${native.isTrusted}:${event.source.name}',
      );
      if (accordionRequests == 1) event.cancel();
    },
  );
  runApp(
    div([
      SdkAccordion(
        id: 'sections',
        controller: sections,
        hiddenUntilFound: true,
        triggerBuilder: (value, _) => Component.text(value),
        panelBuilder: (value) => Component.text(
          value == 'data'
              ? 'Maple receipts and cedar invoices'
              : 'Unrelated records',
        ),
      ),
      SdkCollapsible(
        id: 'details',
        hiddenUntilFound: true,
        trigger: Component.text('Details'),
        content: Component.text('Copper inventory and tin inventory'),
        onChange: (event) {
          root.setAttribute(
            'data-collapsible-request',
            '${++collapsibleRequests}-${event.reason.name}',
          );
          final native = event.event as web.Event;
          root.setAttribute(
            'data-collapsible-cause',
            '${native.type}:${native.isTrusted}:${event.source.name}',
          );
          if (collapsibleRequests == 1) event.cancel();
        },
      ),
      for (final tag in ['button', 'div', 'a'])
        SdkCollapsible(
          id: 'key-panel-$tag',
          triggerTag: tag,
          triggerAttributes: {
            'data-key-trigger': tag,
            if (tag == 'a') 'href': '#key-panel-a',
          },
          trigger: Component.text('Toggle $tag'),
          content: Component.text('Opened with a key'),
          onChange: (change) {
            final event = change.event as web.Event;
            final previous = root.getAttribute('data-key-requests') ?? '';
            root.setAttribute(
              'data-key-requests',
              '$previous $tag:${change.source.name}:${event.isTrusted}',
            );
          },
        ),
    ]),
  );
}
