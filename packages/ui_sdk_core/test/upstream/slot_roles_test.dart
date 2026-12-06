// Ports upstream test/slot-roles.test.ts: what development builds check of a
// slot's declared role.
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  late List<String> warnings;
  setUp(() {
    warnings = [];
    SdkDevtools.output = warnings.add;
  });
  tearDown(() {
    SdkDevtools.output = null;
    SdkDevtools.strict = false;
  });

  test('writes the declared role, from state too, over one in attrs', () {
    var decorative = false;
    final root = SlotRole(
      roleOf: (state) => state == true ? 'none' : 'separator',
      roles: const ['none', 'separator'],
    );
    const label = SlotRole(role: 'note');
    String? roleOf(SlotRole slot, String name, {Map<String, Object?>? own}) =>
        slotRoleAttrs(
              slot,
              name,
              state: decorative,
              own: own ?? const {},
              component: 'sep',
              id: 's',
            )['role']
            as String?;
    expect(roleOf(root, 'root'), 'separator');
    decorative = true;
    expect(roleOf(root, 'root'), 'none');
    expect(roleOf(label, 'label', own: {'role': 'status'}), 'note');
    expect(warnings, [
      contains(
        'the "label" part declares its role, and its `attrs` writes one too',
      ),
    ]);
  });

  test("warns once per need a role's slot doesn't meet", () {
    checkSlotRoles({
      'list': const SlotRole(role: 'listbox', keys: ['ArrowDown']),
      'item': const SlotRole(role: 'option'),
      'typo': const SlotRole(role: 'lisbox'),
      'picked': SlotRole(roleOf: (_) => 'none'),
    }, component: 'picker');
    expect(warnings, [
      contains(
        'the "list" part is a listbox, which lists `keys`, so its slot needs an `on.keydown`',
      ),
      contains(
        'the "item" part is an option, which takes focus, so its slot needs `focus`',
      ),
      contains(
        'the "item" part is an option, which activates, so its slot needs `press`',
      ),
      contains('the "typo" part\'s role "lisbox" isn\'t a WAI-ARIA role'),
      contains(
        'the "picked" part picks its role from state, so its slot lists every role it can pick',
      ),
    ]);
  });

  test(
    "warns about keys no keydown handles, on a role the types don't ask for keys",
    () {
      checkSlotRoles({
        'group': const SlotRole(role: 'group', keys: ['Enter']),
      }, component: 'keyed');
      expect(warnings, [
        contains(
          'the "group" part is a group, which lists `keys`, so its slot needs an `on.keydown`',
        ),
      ]);
    },
  );

  test("warns when a role picked from state isn't one the slot lists", () {
    final root = SlotRole(roleOf: (_) => 'status', roles: const ['none']);
    checkSlotRoles({'root': root}, component: 'pick');
    slotRoleAttrs(root, 'root', component: 'pick', id: 'p');
    expect(warnings, [
      contains(
        "picked the role \"status\", which its slot's `roles` doesn't list",
      ),
    ]);
  });

  test(
    "warns once about ARIA a part's role doesn't take, or a state it renders without",
    () {
      var decorative = false;
      final line = SlotRole(
        roleOf: (state) => state == true ? 'none' : 'separator',
        roles: const ['none', 'separator'],
      );
      const box = SlotRole(role: 'checkbox', focus: 'native', press: true);
      final unset = SlotRole(role: 'option', focus: 'roving', press: true);
      const range = SlotRole(
        role: 'slider',
        focus: 'native',
        keys: ['ArrowUp'],
        keydown: true,
      );
      final written = SlotRole(role: 'option', focus: 'roving', press: true);
      final own = <SlotRole, Map<String, Object?>>{
        line: {'aria-orientation': 'vertical'},
        box: {},
        unset: {'aria-selected': null},
        range: {'type': 'range', 'aria-valuenow': null},
        written: {'aria-selected': null},
      };
      final names = {
        line: 'line',
        box: 'box',
        unset: 'unset',
        range: 'range',
        written: 'written',
      };
      void render(SlotRole slot) => slotRoleAttrs(
        slot,
        names[slot]!,
        state: decorative,
        own: own[slot]!,
        live: identical(slot, written) ? {'aria-selected': 'false'} : null,
        component: 'aria',
        id: 'a',
      );
      checkSlotRoles({
        for (final slot in names.keys) names[slot]!: slot,
      }, component: 'aria');
      names.keys.forEach(render);
      expect(warnings, [
        contains('the "box" part is a checkbox, which needs `aria-checked`'),
        contains('the "unset" part is an option, which needs `aria-selected`'),
      ]);
      decorative = true;
      render(line);
      render(line);
      expect(warnings.sublist(2), [
        contains(
          'the "line" part is a none, which doesn\'t take `aria-orientation`',
        ),
      ]);
    },
  );

  test('throws instead of warning when strict, as in tests', () {
    SdkDevtools.strict = true;
    expect(
      () => checkSlotRoles({
        'item': const SlotRole(role: 'option', focus: 'roving'),
      }, component: 'strict'),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          '[ui-sdk] strict: the "item" part is an option, which activates, so its slot needs `press`.',
        ),
      ),
    );
  });

  test('is silent in a release build', () {
    SdkDevtools.debugBuildOverride = false;
    addTearDown(() => SdkDevtools.debugBuildOverride = null);
    checkSlotRoles({
      'item': const SlotRole(role: 'option'),
    }, component: 'quiet');
    checkPartName(
      'The trigger',
      connected: true,
      hidden: false,
      named: false,
      component: 'quiet',
    );
    expect(warnings, isEmpty);
  });
}
