import 'dart:convert';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'agentTools exposes act, query, and snapshot schemas and annotations',
    () {
      expect(agentTools.map((t) => t.name), ['act', 'query', 'snapshot']);
      final json =
          jsonDecode(jsonEncode(agentTools.map((t) => t.toJson()).toList()))
              as List<Object?>;
      expect(json, hasLength(3));
      final byName = {
        for (final item in json.cast<Map<String, Object?>>())
          item['name']! as String: item,
      };
      expect(
        (byName['snapshot']!['annotations']! as Map)['readOnlyHint'],
        isTrue,
      );
      expect(
        (byName['act']!['annotations']! as Map)['consequentialHint'],
        isTrue,
      );
      expect(
        (byName['query']!['annotations']! as Map)['untrustedContentHint'],
        isTrue,
      );
    },
  );

  test(
    'AgentToolDispatcher executes snapshot, query, and act as JSON',
    () async {
      final registry = ObservationRegistry();
      final binding = ValueObservationBinding<String>();
      final input = InputController(initial: 'Initial');
      binding.bind(
        registry,
        input,
        component: 'input',
        key: 'value',
        action: 'setValue',
        label: 'Display name',
        read: () => input.value,
        write: input.setValue,
        locked: () => false,
      );

      final dispatcher = AgentToolDispatcher(registry);

      final snap = await dispatcher.call('snapshot') as List<Object?>;
      expect(snap, hasLength(1));
      final first = snap.single! as Map<String, Object?>;
      expect(first['kind'], 'input');
      expect(first['label'], 'Display name');
      expect((first['state']! as Map)['value'], 'Initial');

      final found =
          await dispatcher.call('query', {'text': 'Display'}) as List<Object?>;
      expect(found, hasLength(1));

      final acted =
          await dispatcher.call('act', {
                'steps': [
                  {
                    'ref': 'Display name',
                    'action': 'setValue',
                    'args': ['Acme'],
                  },
                ],
              })
              as Map<String, Object?>;
      expect(acted['ok'], isTrue);
      expect(acted['completed'], 1);
      expect(input.value, 'Acme');

      // Verify full JSON round-trip with no non-serializable objects.
      expect(() => jsonEncode(acted), returnsNormally);

      final unknown = await dispatcher.call('nope') as Map<String, Object?>;
      expect(unknown['error'], contains('Unknown tool'));

      final badAct =
          await dispatcher.call('act', {'steps': 'bad'})
              as Map<String, Object?>;
      expect(badAct['ok'], isFalse);
      expect((badAct['error']! as Map)['step'], 0);

      binding.dispose();
    },
  );

  test('AgentToolDispatcher forwards allow for confirmed actions', () async {
    final registry = ObservationRegistry();
    var pressed = false;
    final control = registry.attach(
      'button',
      label: 'Delete account',
      confirm: 'Delete this account',
      actions: () => {
        'press': (_) {
          pressed = true;
          return true;
        },
      },
    );

    final denied = AgentToolDispatcher(registry, allow: (_, _) => false);
    final resDenied =
        await denied.call('act', {
              'steps': [
                {'ref': 'Delete account', 'action': 'press'},
              ],
            })
            as Map<String, Object?>;
    expect(resDenied['ok'], isFalse);
    expect(pressed, isFalse);

    final approved = AgentToolDispatcher(registry, allow: (_, _) => true);
    final resApproved =
        await approved.call('act', {
              'steps': [
                {'ref': 'Delete account', 'action': 'press'},
              ],
            })
            as Map<String, Object?>;
    expect(resApproved['ok'], isTrue);
    expect(pressed, isTrue);

    control.detach();
  });
}
