@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('an authored trigger menu suggests and chooses', (tester) async {
    final editor = TokenInputController();
    final chosen = <String>[];
    tester.pumpComponent(
      SdkPrimitive(
        definition: triggerMenuPrimitive,
        options: SdkTriggerMenuOptions.declarative(
          id: 'mention',
          editor: editor,
          triggers: const [
            TriggerDefinition(
              '@',
              items: [SelectOption('ada', 'Ada'), SelectOption('alan', 'Alan')],
            ),
          ],
          onSelect: (selection) => chosen.add(selection.item.value),
        ),
        builder: (_) => const SdkTriggerMenuPart(),
      ),
    );
    await pumpEventQueue();
    editor.insert([const TokenText('@a')]);
    await pumpEventQueue();
    final list = web.document.getElementById('mention-suggestions');
    expect(list, isNotNull);
    final alan = web.document.getElementById(
      'mention-suggestions-alan',
    ) as web.HTMLElement;
    alan.dispatchEvent(
      web.PointerEvent('pointerdown', web.PointerEventInit(bubbles: true)),
    );
    alan.click();
    await pumpEventQueue();
    expect(chosen, ['alan']);
  });
}
