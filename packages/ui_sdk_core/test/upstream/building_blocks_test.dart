import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream building-blocks.test.ts cases for
/// createRovingFocus's custom move and Shift reporting, createSelection and
/// createFocusRecovery. Strings stand in for item elements, and [_List]'s
/// `focused` for document focus.

enum _Reason { itemPress, listNavigation }

typedef _Props = ({bool disabled, String? parent});

/// A list with one tab stop, selection and focus recovery, built from the
/// public blocks, like the upstream test's `list` primitive.
class _List {
  _List({
    bool multiple = false,
    int? columns,
    Map<String, String>? pages,
    this.onValueChange,
  }) {
    roving = RovingFocus<_Props, String>(
      focusElement: (el) {
        if (!bound.contains(el)) return false;
        focused = el;
        return true;
      },
      activeElement: () => focused,
      disabled: (item) => item.props.disabled,
      focusable: (item) => !hidden.contains(item.key),
      move: pages != null
          ? (press, context) =>
                press.key == 'PageDown' ? pages[context.from.key] : null
          : columns == null
          ? null
          : (press, context) {
              final index = context.items.indexOf(context.from);
              final by = switch (press.key) {
                'ArrowRight' => 1,
                'ArrowLeft' => -1,
                'ArrowDown' => columns,
                'ArrowUp' => -columns,
                _ => null,
              };
              if (by == null) return null;
              final to = index + by;
              return to < 0 || to >= context.items.length
                  ? null
                  : context.items[to].key;
            },
    );
    selection = SelectionModel<_Reason>(
      keys: () => controlled?.call() ?? value,
      set: (next, reason) {
        var cancelled = false;
        onValueChange?.call(next, reason, () => cancelled = true);
        if (cancelled) return false;
        if (controlled == null) value = next;
        return true;
      },
      order: () => [for (final item in roving.items) item.key],
      multiple: () => multiple,
      selectable: (key) => props[key]?.disabled != true,
    );
    recovery = FocusRecovery<_Props, String>(
      fallback: (lost) => lost.props.parent,
      activeElement: () => focused,
      contains: (el, node) => el == node,
      focusElement: (el) => focused = el,
      isConnected: (node) => bound.contains(node),
    );
  }

  late final RovingFocus<_Props, String> roving;
  late final SelectionModel<_Reason> selection;
  late final FocusRecovery<_Props, String> recovery;
  List<String> Function()? controlled;
  void Function(List<String>, _Reason, void Function() cancel)? onValueChange;
  List<String> value = [];
  String? focused;
  final bound = <String>{};
  final hidden = <String>{};
  final props = <String, _Props>{};
  final unbind = <String, void Function()>{};

  void add(
    String key, {
    bool disabled = false,
    String? parent,
    bool hidden = false,
  }) {
    if (hidden) this.hidden.add(key);
    final p = (disabled: disabled, parent: parent);
    props[key] = p;
    bound.add(key);
    final a = roving.bind(key, key, p), b = recovery.bind(key, key, p);
    unbind[key] = () {
      a();
      b();
    };
  }

  /// The keys of the bound items with the tab stop.
  List<String> stops() => [
    for (final key in bound)
      if (roving.tabIndex(key) == 0) key,
  ];

  /// Renders a hidden item again, focusable, and lets the group re-read it.
  void show(String key) {
    hidden.remove(key);
    roving.check();
  }

  void focus(String key) {
    focused = key;
    roving.focused(key);
    recovery.focusIn(key);
  }

  /// Like an element leaving the page: focus falls to the page.
  void remove(String key) {
    bound.remove(key);
    if (focused == key) focused = null;
  }

  void press(String key, {bool shift = false}) {
    final from = focused!;
    final moved = roving.keydown(from, RovingKey(key, shift: shift));
    if (moved != null && moved.key != from) recovery.focusOut(from);
    if (moved != null && moved.shift) {
      selection.extend(moved.key, _Reason.listNavigation, from: moved.from);
    }
  }
}

const _why = _Reason.itemPress;

void main() {
  group('createRovingFocus', () {
    test('a custom move serves any shape, like a grid', () {
      final list = _List(columns: 2);
      for (final key in ['a', 'b', 'c', 'd']) {
        list.add(key);
      }
      list.focus('a');
      list.press('ArrowDown');
      expect(list.focused, 'c');
      list.press('ArrowRight');
      expect(list.focused, 'd');
    });

    Future<void> tick() => Future<void>.delayed(Duration.zero);
    _List abc({Map<String, String>? pages}) {
      final list = _List(pages: pages);
      for (final key in ['a', 'b', 'c']) {
        list.add(key);
      }
      return list;
    }

    test(
      "a move to an item that isn't rendered yet focuses it once it binds",
      () async {
        final list = abc(pages: {'b': 'd'});
        list.focus('b');
        list.press('PageDown');
        // The page turns: the old items leave, which drops focus to the
        // page, and the new ones bind.
        for (final key in ['a', 'b', 'c']) {
          list.unbind[key]!();
          list.remove(key);
        }
        list.add('d');
        list.add('e');
        await tick();
        expect(list.focused, 'd');
        expect(list.stops(), ['d']);
      },
    );

    test(
      "an item that renders again doesn't take focus it didn't have",
      () async {
        final list = abc();
        list.focus('a');
        list.unbind['b']!();
        list.remove('b');
        list.add('b');
        await tick();
        expect(list.focused, 'a');
        // Nor focus that went to the page in between.
        list.focus('a');
        list.focused = null;
        list.unbind['a']!();
        list.remove('a');
        list.add('a');
        await tick();
        expect(list.focused, isNull);
      },
    );

    test(
      "a move to an item that can't take focus yet focuses it once it can",
      () async {
        final list = abc(pages: {'b': 'd'});
        list.add('d', hidden: true);
        list.focus('b');
        list.press('PageDown');
        expect(list.focused, 'b');
        // The item renders again, focusable, like a calendar's next month.
        list.show('d');
        await tick();
        expect(list.focused, 'd');
      },
    );

    test(
      "a pending move doesn't take focus that went elsewhere meanwhile",
      () async {
        final list = abc(pages: {'b': 'd'});
        list.focus('b');
        list.press('PageDown');
        list.focused = 'outside';
        list.add('d');
        await tick();
        expect(list.focused, 'outside');
      },
    );

    test(
      "a move to an item that never renders gives the stop back to the group's rules",
      () async {
        final list = abc(pages: {'b': 'z'});
        list.focus('b');
        list.press('PageDown');
        expect(list.stops(), isEmpty);
        await tick();
        await tick();
        expect(list.stops(), ['b']);
        expect(list.focused, 'b');
      },
    );

    test(
      'a later row takes focus after the stop returned to a mounted row',
      () async {
        final list = abc(pages: {'b': 'd'});
        list.focus('b');
        list.press('PageDown');
        await tick();
        await tick();
        expect(list.stops(), ['b']);
        list.add('d');
        expect(list.focused, 'd');
        expect(list.stops(), ['d']);
      },
    );

    test("focus on an item that isn't rendered yet waits for it", () async {
      final list = abc();
      list.roving.focus('d');
      list.add('d');
      await tick();
      expect(list.focused, 'd');
    });

    test('remember moves the stop to an item whose focus went elsewhere', () {
      final list = abc();
      list.focus('a');
      list.roving.remember('c');
      expect(list.focused, 'a');
      expect(list.stops(), ['c']);
      // The group keeps it there, as it would for an item focused last.
      list.roving.check();
      expect(list.stops(), ['c']);
    });

    test('Shift is reported, so a list can extend its selection', () {
      final calls = <(List<String>, _Reason)>[];
      final list = _List(
        multiple: true,
        onValueChange: (value, reason, _) => calls.add((value, reason)),
      );
      for (final key in ['a', 'b', 'c']) {
        list.add(key);
      }
      list.focus('a');
      list.press('ArrowDown', shift: true);
      expect(calls.last.$1, ['a', 'b']);
      expect(calls.last.$2, _Reason.listNavigation);
    });
  });

  group('createSelection', () {
    _List setup({bool multiple = true}) {
      final list = _List(multiple: multiple);
      for (final key in ['a', 'b', 'c']) {
        list.add(key);
      }
      list.add('d', disabled: true);
      list.add('e');
      return list;
    }

    test('choose, toggle and select all', () {
      final list = setup();
      final selection = list.selection;
      selection.choose('b', _why);
      expect(list.value, ['b']);
      selection.toggle('c', _why);
      expect(list.value, ['b', 'c']);
      selection.toggle('b', _why);
      expect(list.value, ['c']);
      selection.toggleAll(_why);
      expect(list.value, ['c', 'a', 'b', 'e']);
      selection.toggleAll(_why);
      expect(list.value, <String>[]);
    });

    test(
      'ranges start at the anchor, keep its base, skip disabled items and can shrink',
      () {
        final list = setup();
        final selection = list.selection;
        selection.choose('a', _why);
        selection.toggle('c', _why);
        selection.extend('e', _why);
        expect(list.value, ['a', 'c', 'e']);
        selection.extend('a', _why);
        expect(list.value, ['a', 'c', 'b']);
        selection.extend('e', _why, additive: false);
        expect(list.value, ['c', 'e']);
      },
    );

    test(
      'a controlled value that comes back in another order keeps the anchor',
      () {
        var chosen = <String>[];
        final list = setup();
        final selection = list.selection;
        // The owner keeps its own order, and hands over a new list every render.
        void render() {
          final value = [...chosen]..sort((a, b) => b.compareTo(a));
          list.controlled = () => value;
          list.onValueChange = (next, _, _) => chosen = next;
        }

        render();
        selection.toggle('a', _why);
        render();
        selection.toggle('b', _why);
        render();
        expect(list.controlled!(), ['b', 'a']);
        expect(selection.anchor, 'b');
        render();
        expect(selection.anchor, 'b');
        selection.extend('e', _why);
        expect(chosen, ['a', 'b', 'c', 'e']);
      },
    );

    test(
      'a value from outside starts ranges over, and a refused change moves no anchor',
      () {
        final list = setup();
        final selection = list.selection;
        selection.choose('a', _why);
        list.controlled = () => ['e'];
        expect(selection.anchor, isNull);
        list.controlled = null;
        list.value = ['e'];
        list.onValueChange = (_, _, cancel) => cancel();
        selection.choose('b', _why);
        expect(list.value, ['e']);
        expect(selection.anchor, isNull);
      },
    );

    test('single mode chooses, and toggling the selected item clears it', () {
      final list = setup(multiple: false);
      final selection = list.selection;
      selection.extend('c', _why);
      expect(list.value, ['c']);
      selection.toggleAll(_why);
      expect(list.value, ['c']);
      selection.toggle('c', _why);
      expect(list.value, <String>[]);
    });
  });

  group('createFocusRecovery', () {
    test('focus that leaves with its part goes to the fallback', () async {
      final list = _List()
        ..add('a')
        ..add('b', parent: 'a');
      list.focus('b');
      // Like a framework removing the part: the element goes, then its cleanup runs.
      list.remove('b');
      list.unbind['b']!();
      await Future<void>.delayed(Duration.zero);
      expect(list.focused, 'a');
    });

    test('focus that moved elsewhere first stays there', () async {
      final list = _List()
        ..add('a')
        ..add('b', parent: 'a');
      list.bound.add('other');
      list.focus('b');
      list.focused = 'other';
      list.recovery.focusOut('b');
      await Future<void>.delayed(Duration.zero);
      list.remove('b');
      list.unbind['b']!();
      await Future<void>.delayed(Duration.zero);
      expect(list.focused, 'other');
    });

    // Like a framework binding a part again in one update: its cleanup runs,
    // then it binds again, with focus still inside.
    _List rebound() {
      final list = _List()
        ..add('fallback')
        ..add('a', parent: 'fallback');
      list.focus('a');
      list.unbind['a']!();
      list.unbind['a'] = list.recovery.bind('a', 'a', list.props['a']!);
      return list;
    }

    test('a part bound again with focus inside keeps focus', () async {
      final list = rebound();
      await Future<void>.delayed(Duration.zero);
      expect(list.focused, 'a');
    });

    test(
      'a part bound again with focus inside sends focus to the fallback when '
      'it leaves',
      () async {
        final list = rebound();
        await Future<void>.delayed(Duration.zero);
        expect(list.focused, 'a');
        list.remove('a');
        list.unbind['a']!();
        await Future<void>.delayed(Duration.zero);
        expect(list.focused, 'fallback');
      },
    );
  });
}
