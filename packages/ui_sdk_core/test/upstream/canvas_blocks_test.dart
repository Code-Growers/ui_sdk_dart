import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream canvas-blocks.test.ts cases for
/// createConnect, createPreview, createLasso and the agent's lookup by ref.
/// Screen boxes stand in for the bound elements' getBoundingClientRect.
CanvasRect rect(double left, double top, double width, double height) =>
    (left: left, top: top, right: left + width, bottom: top + height);

void main() {
  group('createConnect', () {
    // Ports sit at canvas points; the viewport is at rest, so screen = canvas.
    const places = <String, (double, double)>{
      'a.out': (100, 50),
      'b.in': (300, 50),
      'c.in': (100, 200),
    };
    final viewport = CanvasViewportController();
    Map<String, CanvasRect> ports() => {
      for (final MapEntry(:key, value: (x, y)) in places.entries)
        key: rect(x - 4, y - 4, 8, 8),
    };

    test(
      'the keyboard starts from a port, arrows go to the nearest target that way, Enter connects',
      () {
        final calls = <(String, String)>[];
        final connect = ConnectController(
          ports: ports,
          connect: (from, to, _) {
            calls.add((from, to));
            return true;
          },
          canConnect: (_, to) => to.endsWith('.in'),
          point: (x, y) => viewport.toCanvas((x: x, y: y)),
        );
        expect(connect.start('a.out'), isTrue);
        expect(connect.draft?.from, 'a.out');
        expect(connect.draft?.to, isNull);
        expect(connect.draft?.keyboard, isTrue);
        connect.keydown('ArrowDown');
        expect(connect.draft?.to, 'c.in');
        expect((connect.draft?.x, connect.draft?.y), (100, 200));
        connect.keydown('ArrowLeft');
        // Nothing lies left of c.in, so it stays.
        expect(connect.draft?.to, 'c.in');
        connect.keydown('ArrowRight');
        connect.keydown('Enter');
        expect(calls, [('a.out', 'b.in')]);
        expect(connect.draft, isNull);
      },
    );

    test('Escape lets go without connecting, and role marks each port', () {
      var connected = false;
      final connect = ConnectController(
        ports: ports,
        connect: (_, _, _) => connected = true,
        canConnect: (_, to) => to.endsWith('.in'),
      );
      connect.start('a.out');
      expect(connect.role('a.out'), ConnectRole.source);
      expect(connect.role('b.in'), ConnectRole.candidate);
      expect(connect.keydown('Escape'), isTrue);
      expect(connect.draft, isNull);
      expect(connected, isFalse);
    });

    test("a port no target can take doesn't start", () {
      final connect = ConnectController(
        ports: ports,
        connect: (_, _, _) => true,
        canConnect: (_, _) => false,
      );
      expect(connect.start('a.out'), isFalse);
    });
  });

  group('createPreview', () {
    ({OptionPreview preview, String? Function() value, List<PreviewReason> log})
    peek() {
      String? value = 'light';
      final log = <PreviewReason>[];
      late final OptionPreview preview;
      preview = OptionPreview(
        value: () => value,
        set: (_, reason) {
          log.add(reason);
          return true;
        },
        choose: (key) {
          value = key;
          return true;
        },
        disabled: (key) => key == 'off',
      );
      return (preview: preview, value: () => value, log: log);
    }

    test('shows an option without choosing it, and Enter keeps it', () {
      final (:preview, :value, :log) = peek();
      preview.show('dark', reason: PreviewReason.listNavigation);
      expect((value(), preview.preview), ('light', 'dark'));
      preview.keydown('Enter', 'dark');
      expect((value(), preview.preview), ('dark', null));
      expect(log, [PreviewReason.listNavigation, PreviewReason.itemPress]);
    });

    test(
      'Escape puts the page back; the chosen and disabled options preview as nothing',
      () {
        final (:preview, value: _, log: _) = peek();
        preview.show('dark');
        preview.keydown('Escape', 'dark');
        expect(preview.preview, isNull);
        expect(preview.show('light'), isFalse);
        expect(preview.show('off'), isFalse);
      },
    );
  });

  group('createLasso', () {
    // A surface at (100, 100) with cards at its corners and middle.
    final surface = rect(100, 100, 400, 300);
    final cards = {
      'a': rect(110, 110, 60, 40),
      'b': rect(400, 110, 60, 40),
      'c': rect(110, 300, 60, 40),
      'd': rect(280, 200, 60, 40),
    };
    ({LassoController lasso, List<String> Function() selected, List sets})
    mount({List<String> selected = const [], String? locked}) {
      var current = selected;
      final sets = [];
      final lasso = LassoController(
        items: () => cards,
        selected: () => current,
        set: (keys) {
          sets.add(keys);
          current = keys;
          return true;
        },
        selectable: (key) => key != locked,
      );
      return (lasso: lasso, selected: () => current, sets: sets);
    }

    test(
      'a rectangle selects every card it touches, once, when the pointer lifts',
      () {
        final (:lasso, :selected, :sets) = mount();
        lasso.pointerDown(surface, 105, 105);
        lasso.pointerMove(300, 215);
        // Relative to the surface, and it touches a and d.
        final draft = lasso.draft!;
        expect(
          (draft.left, draft.top, draft.right, draft.bottom),
          (5, 5, 200, 115),
        );
        expect(draft.keys, ['a', 'd']);
        expect(lasso.touches('d'), isTrue);
        expect(sets, isEmpty);
        lasso.pointerUp(300, 215);
        expect(sets, hasLength(1));
        expect(selected(), ['a', 'd']);
        expect(lasso.draft, isNull);
      },
    );

    test(
      "Shift adds to the selection, and cards that can't be selected are skipped",
      () {
        final (:lasso, :selected, sets: _) = mount(
          selected: ['b'],
          locked: 'c',
        );
        lasso.pointerDown(surface, 105, 495, shift: true);
        // Up and to the right, over c and d.
        lasso.pointerMove(300, 200);
        lasso.pointerUp(300, 200);
        expect(selected(), ['b', 'd']);
      },
    );

    test(
      'Escape lets go without selecting, and keeps the press from anything around it',
      () {
        final (:lasso, :selected, :sets) = mount(selected: ['b']);
        lasso.pointerDown(surface, 105, 105);
        lasso.pointerMove(300, 215);
        // Handled, so the adapter stops it reaching anything around.
        expect(lasso.keydown('Escape'), isTrue);
        expect(lasso.draft, isNull);
        lasso.pointerUp(300, 215);
        expect(sets, isEmpty);
        expect(selected(), ['b']);
      },
    );

    test(
      'a second finger pressing the surface mid-rectangle leaves it to the first finger',
      () {
        final (:lasso, :selected, :sets) = mount();
        lasso.pointerDown(surface, 105, 105, pointerId: 1);
        lasso.pointerMove(300, 215, pointerId: 1);
        expect(
          lasso.pointerDown(surface, 450, 350, pointerId: 2, primary: false),
          isFalse,
        );
        lasso.pointerUp(450, 350, pointerId: 2);
        expect(sets, isEmpty);
        lasso.pointerUp(300, 215, pointerId: 1);
        expect(sets, hasLength(1));
        expect(selected(), ['a', 'd']);
      },
    );

    test("a press that doesn't move past the threshold selects nothing", () {
      final (:lasso, :selected, :sets) = mount(selected: ['a']);
      lasso.pointerDown(surface, 300, 300);
      lasso.pointerUp(301, 301);
      expect(sets, isEmpty);
      expect(selected(), ['a']);
    });
  });

  group('history and the agent bridge', () {
    test("finds a control by ref past the snapshot's limit", () async {
      final registry = ObservationRegistry();
      final values = List.filled(120, '');
      for (var i = 0; i < 120; i++) {
        registry.attach(
          'input',
          label: 'Field $i',
          read: () => {'value': values[i]},
          actions: () => {
            'setValue': (args) {
              values[i] = args.single as String;
              return true;
            },
          },
        );
      }
      final found = registry.query(text: 'Field 119');
      final ref = found.first.ref;
      final staged = await stageChanges(registry, [StagedChange(ref, 'Ada')]);
      expect(staged.applied, hasLength(1));
      expect(values[119], 'Ada');
    });
  });
}
