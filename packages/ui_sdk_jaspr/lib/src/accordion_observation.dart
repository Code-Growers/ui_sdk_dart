import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

import 'observation_names.dart';

Iterable<AgentItem> observedAccordionTriggers(
  AccordionController controller,
  Iterable<({String key, web.HTMLElement el, bool disabled})> triggers, {
  String? region,
}) sync* {
  final available = controller.items.toSet();
  for (final trigger in triggers) {
    final key = trigger.key, el = trigger.el;
    if (!available.contains(key) || !visibleObservationChoice(el)) continue;
    available.remove(key);
    final label = nativeAccessibleName(el);
    yield AgentItem(
      key,
      label.isEmpty ? key : label,
      disabled:
          trigger.disabled ||
          controller.isDisabled(key) ||
          el.hasAttribute('data-disabled') ||
          el.matches(':disabled') ||
          controller.canToggle(key) && disabledObservationChoice(el),
      confirm: agentChoiceConfirm(el, region),
    );
  }
}
