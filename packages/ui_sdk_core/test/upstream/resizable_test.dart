import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream resizable.test.ts cases. Upstream tests its
/// pure layout helpers; Dart keeps them inside [ResizableController], so each
/// helper call becomes a controller measured at 100 pixels, where a pixel is
/// one percent.
var _ids = 0;
ResizablePanel _panel({
  double min = 0,
  double max = 100,
  bool collapsible = false,
  double? collapsed,
  double? initial,
}) => ResizablePanel(
  'p${_ids++}',
  min: PanelSize(min),
  max: PanelSize(max),
  collapsible: collapsible,
  collapsed: collapsed == null ? null : PanelSize(collapsed),
  initial: initial == null ? null : PanelSize(initial),
);

ResizableController _group(
  List<double>? layout,
  List<ResizablePanel> panels, {
  List<int> locked = const [],
  ResizableStorage? storage,
  String? autoSaveId,
  bool vertical = false,
  void Function(ValueChange<List<double>, ResizeReason>)? onChange,
}) => ResizableController(
  panels,
  initial: layout,
  disabledHandles: locked,
  storage: storage,
  autoSaveId: autoSaveId,
  vertical: vertical,
  onChange: onChange,
)..measure(100);

List<double> _resizeAt(
  List<double> layout,
  List<ResizablePanel> panels,
  int handle,
  double delta, {
  List<int> locked = const [],
}) {
  final c = _group(layout, panels, locked: locked);
  c.beginDrag(handle);
  c.drag(delta);
  c.end();
  return c.layout;
}

Matcher _near(List<double> expected) => pairwiseCompare<num, double>(
  expected,
  (a, b) => (a - b).abs() < 1e-6,
  'within 1e-6 of',
);

void main() {
  group('sizes', () {
    test(
      'numbers are percentages, and pixel and rem sizes resolve against the space',
      () {
        expect(const PanelSize(30).resolve(0, 16), 30);
        expect(const PanelSize.pixels(200).resolve(800, 16), 25);
        expect(const PanelSize.rem(10).resolve(800, 20), 25);
      },
    );

    test('pixel sizes stay unknown until the group is measured', () {
      expect(const PanelSize.pixels(200).resolve(0, 16), isNull);
      final c = ResizableController(
        const [
          ResizablePanel('a', min: PanelSize.pixels(200)),
          ResizablePanel('b'),
        ],
        initial: [10, 90],
      );
      expect(c.layout, [10, 90]);
      expect(c.bounds(0).min, 0);
    });

    test(
      'constraints keep collapsed at most the minimum and the maximum at least the minimum',
      () {
        final c = _group(
          [50, 50],
          [
            const ResizablePanel(
              'a',
              min: PanelSize(30),
              max: PanelSize(20),
              collapsed: PanelSize(40),
            ),
            _panel(),
          ],
        );
        expect(c.layout, [30, 70]);
        expect(c.bounds(0), (min: 30.0, max: 30.0));
        expect(c.collapse('a'), isFalse);
      },
    );
  });

  group('settling', () {
    List<ResizablePanel> sidebar() => [
      _panel(min: 20, collapsible: true),
      _panel(),
    ];

    test(
      'an open panel collapses past half the way to collapsed, and stops at its minimum before',
      () {
        expect(_resizeAt([30, 70], sidebar(), 0, -19), [20, 80]);
        expect(_resizeAt([30, 70], sidebar(), 0, -21), [0, 100]);
      },
    );

    test('a collapsed panel opens to its minimum past half the way there', () {
      expect(_resizeAt([0, 100], sidebar(), 0, 9), [0, 100]);
      expect(_resizeAt([0, 100], sidebar(), 0, 11), [20, 80]);
    });

    test('keys collapse one step past the minimum and open one step out', () {
      final open = _group([20, 80], sidebar());
      open.key(0, 'ArrowLeft');
      expect(open.layout, [0, 100]);
      final shut = _group([0, 100], sidebar());
      shut.key(0, 'ArrowRight');
      expect(shut.layout, [20, 80]);
    });

    test("a panel that can't collapse stops at its minimum", () {
      expect(_resizeAt([30, 70], [_panel(min: 20), _panel()], 0, -25), [
        20,
        80,
      ]);
    });
  });

  group('moving a handle', () {
    test('the panels on either side give and take the same amount', () {
      expect(_resizeAt([30, 70], [_panel(), _panel()], 0, 10), [40, 60]);
      expect(_resizeAt([30, 70], [_panel(), _panel()], 0, -10), [20, 80]);
    });

    test('returns the same array when nothing can move', () {
      expect(_resizeAt([30, 70], [_panel(max: 30), _panel()], 0, 10), [30, 70]);
      expect(_resizeAt([30, 70], [_panel(), _panel()], 0, 0), [30, 70]);
      final c = _group([30, 70], [_panel(), _panel()]);
      expect(c.beginDrag(1), isFalse);
    });

    test('a panel at its minimum passes the rest on to the next one', () {
      final panels = [_panel(), _panel(min: 20), _panel()];
      expect(_resizeAt([20, 30, 50], panels, 0, 30), [50, 20, 30]);
    });

    test(
      'a disabled handle stops the cascade either way, so the panels past it keep their sizes',
      () {
        final panels = [_panel(), _panel(min: 20), _panel(), _panel(min: 10)];
        const layout = [20.0, 30.0, 30.0, 20.0];
        expect(_resizeAt(layout, panels, 0, 30, locked: [1]), [30, 20, 30, 20]);
        expect(_resizeAt(layout, panels, 2, -40, locked: [1]), [20, 30, 0, 50]);
        expect(_resizeAt([20, 30, 0, 50], panels, 2, -5, locked: [1]), [
          20,
          30,
          0,
          50,
        ]);
        expect(_resizeAt(layout, panels, 0, 30), [50, 20, 10, 20]);
      },
    );

    test("a handle's bounds stop at a disabled handle", () {
      final panels = [_panel(), _panel(min: 20), _panel()];
      expect(_group([20, 30, 50], panels, locked: [1]).bounds(0), (
        min: 0.0,
        max: 30.0,
      ));
      expect(_group([20, 30, 50], panels).bounds(0), (min: 0.0, max: 80.0));
    });

    test('the growing panel stops at its maximum', () {
      expect(_resizeAt([20, 80], [_panel(max: 40), _panel()], 0, 50), [40, 60]);
    });

    test(
      'a shrinking panel collapses past half the way, and the other takes all it frees',
      () {
        List<ResizablePanel> panels() => [
          _panel(min: 20, collapsible: true),
          _panel(),
        ];
        expect(_resizeAt([30, 70], panels(), 0, -15), [20, 80]);
        expect(_resizeAt([30, 70], panels(), 0, -21), [0, 100]);
      },
    );

    test('dragging a collapsed panel open snaps it to its minimum', () {
      List<ResizablePanel> panels() => [
        _panel(min: 20, collapsible: true),
        _panel(),
      ];
      expect(_resizeAt([0, 100], panels(), 0, 5), [0, 100]);
      expect(_resizeAt([0, 100], panels(), 0, 12), [20, 80]);
    });

    test(
      'a collapse that frees more than the other panel can take stops at the minimum',
      () {
        final panels = [_panel(min: 20, collapsible: true), _panel(max: 75)];
        expect(_resizeAt([30, 70], panels, 0, -25), [25, 75]);
      },
    );

    test(
      "a collapsed panel stays shut when its neighbours can't free its minimum",
      () {
        final panels = [_panel(min: 30, collapsible: true), _panel(min: 80)];
        expect(_resizeAt([0, 100], panels, 0, 40), [0, 100]);
      },
    );

    test('Home and End go as far as the panels allow', () {
      final panels = [
        _panel(min: 10, max: 60, collapsible: true),
        _panel(min: 30),
      ];
      expect(_group([30, 70], panels).bounds(0), (min: 0.0, max: 60.0));
      expect(_group([30, 70], [_panel(min: 10), _panel(min: 50)]).bounds(0), (
        min: 10.0,
        max: 50.0,
      ));
      final home = _group([30, 70], panels)..key(0, 'Home');
      expect(home.layout, [0, 100]);
      final end = _group([30, 70], panels)..key(0, 'End');
      expect(end.layout, [60, 40]);
    });

    test(
      'every handle\'s bounds at once work each handle out alone when a panel can collapse or is out of its bounds',
      () {
        expect(
          _group(
            [30, 70],
            [_panel(min: 20, collapsible: true), _panel()],
          ).bounds(0),
          (min: 0.0, max: 100.0),
        );
      },
    );
  });

  group('fitting a layout', () {
    test("a layout that doesn't add up to 100 is scaled", () {
      expect(_group([1, 3], [_panel(), _panel()]).layout, [25, 75]);
    });

    test(
      'sizes settle into their bounds, and the difference goes to panels that can take it',
      () {
        expect(_group([10, 90], [_panel(min: 20), _panel()]).layout, [20, 80]);
        expect(_group([50, 50], [_panel(max: 30), _panel()]).layout, [30, 70]);
      },
    );

    test('collapsed panels stay collapsed', () {
      expect(
        _group(
          [0, 50, 50],
          [_panel(min: 20, collapsible: true), _panel(), _panel()],
        ).layout,
        [0, 50, 50],
      );
    });

    test(
      "a collapsed panel stays collapsed when the panel before it can't take the rest",
      () {
        expect(
          _group(
            [100, 0],
            [_panel(max: 90), _panel(min: 35, collapsible: true)],
          ).layout,
          [100, 0],
        );
      },
    );

    test('the rest opens a collapsed panel when it fits there', () {
      expect(
        _group(
          [100, 0],
          [_panel(max: 66.7), _panel(min: 20, collapsible: true)],
        ).layout,
        _near([66.7, 33.3]),
      );
    });

    test("panels without a default share what's left evenly", () {
      expect(
        ResizableController([_panel(initial: 40), _panel(), _panel()]).layout,
        [40, 30, 30],
      );
      expect(
        ResizableController([_panel(), _panel(), _panel()]).layout,
        _near([100 / 3, 100 / 3, 100 / 3]),
      );
    });

    test(
      'panels that stay keep their sizes relative to each other when one comes',
      () {
        const a = ResizablePanel('a'),
            b = ResizablePanel('b'),
            c = ResizablePanel('c', initial: PanelSize(20));
        final r = ResizableController([a, b], initial: [25, 75]);
        r.replacePanels([a, b, c]);
        expect(r.layout, [20, 60, 20]);
        r.replacePanels([a, b]);
        expect(r.layout, [25, 75]);
      },
    );
  });

  group('panels and keys', () {
    test(
      'resizing a panel goes through the handle after it, or before it for the last',
      () {
        final panels = [_panel(), _panel(), _panel()];
        final first = _group([30, 40, 30], panels);
        first.resize(0, const PanelSize(20));
        expect(first.layout, [20, 50, 30]);
        final last = _group([30, 40, 30], panels);
        last.resize(2, const PanelSize(40));
        expect(last.layout, [30, 30, 40]);
      },
    );

    test(
      'Enter collapses the panel before a handle, or the one after when only it can',
      () {
        final before = _group(
          [50, 50],
          [_panel(min: 10, collapsible: true), _panel()],
        );
        expect(before.toggle(0), isTrue);
        expect(before.isCollapsed(0), isTrue);
        final after = _group(
          [50, 50],
          [_panel(), _panel(min: 10, collapsible: true)],
        );
        expect(after.toggle(0), isTrue);
        expect(after.isCollapsed(1), isTrue);
        expect(_group([50, 50], [_panel(), _panel()]).toggle(0), isFalse);
      },
    );

    test('arrows follow the axis, and swap right to left', () {
      double? first(
        String key, {
        bool vertical = false,
        bool rtl = false,
        bool shift = false,
      }) {
        final c = _group([50, 50], [_panel(), _panel()], vertical: vertical);
        if (!c.key(0, key, rtl: rtl, shift: shift)) return null;
        return c.layout.first - 50;
      }

      expect(first('ArrowRight'), 1);
      expect(first('ArrowRight', rtl: true), -1);
      expect(first('ArrowDown'), isNull);
      expect(first('ArrowDown', vertical: true), 1);
      expect(first('ArrowUp', vertical: true, shift: true), -10);
    });
  });

  group('saved layouts', () {
    ResizableStorage memory(Map<String, String> items) =>
        ResizableStorage((k) => items[k], (k, v) => items[k] = v);
    List<ResizablePanel> named(List<String> ids) => [
      for (final id in ids) ResizablePanel(id),
    ];

    test('each set of panels keeps its own layout', () {
      final storage = memory({});
      ResizableController load(List<String> ids) => ResizableController(
        named(ids),
        storage: storage,
        autoSaveId: 'editor',
      );
      load(['a', 'b']).setLayout([25, 75]);
      load(['a', 'b', 'c']).setLayout([20, 60, 20]);
      expect(load(['a', 'b']).layout, [25, 75]);
      expect(load(['a', 'b', 'c']).layout, [20, 60, 20]);
      expect(load(['a', 'c']).layout, [50, 50]);
    });

    test('broken or blocked storage loads nothing', () {
      final items = {resizableStorageKey('editor'): '{'};
      expect(
        ResizableController(
          named(['a', 'b']),
          storage: memory(items),
          autoSaveId: 'editor',
        ).layout,
        [50, 50],
      );
      final blocked = ResizableStorage(
        (_) => throw StateError('blocked'),
        (_, _) => throw StateError('blocked'),
      );
      final c = ResizableController(
        named(['a', 'b']),
        storage: blocked,
        autoSaveId: 'editor',
      );
      expect(c.layout, [50, 50]);
      expect(() => c.setLayout([30, 70]), returnsNormally);
    });
  });

  group('the primitive without a DOM', () {
    List<ResizablePanel> sidebar() => const [
      ResizablePanel(
        'sidebar',
        initial: PanelSize(30),
        min: PanelSize(20),
        collapsible: true,
      ),
      ResizablePanel('main'),
    ];

    test("starts at its panels' defaults without reporting a change", () {
      var changes = 0;
      final c = ResizableController(sidebar(), onChange: (_) => changes++)
        ..measure(1000);
      expect(c.layout, [30, 70]);
      expect(changes, 0);
    });

    test('a drag reports every move and completes once', () {
      final changes = <List<Object>>[];
      final commits = <List<double>>[];
      final c = ResizableController(
        sidebar(),
        onChange: (e) => changes.add([e.value, e.reason]),
        onCommit: (e) => commits.add(e.value),
      )..measure(1000);
      c.beginDrag(0);
      c.drag(50);
      c.drag(100);
      c.end();
      expect(changes, [
        [
          [35.0, 65.0],
          ResizeReason.drag,
        ],
        [
          [40.0, 60.0],
          ResizeReason.drag,
        ],
      ]);
      expect(commits, [
        [40, 60],
      ]);
    });

    test(
      'a controlled group whose owner passes back the last move after the drag ends saves that move',
      () async {
        final saved = <String, String>{};
        final storage = ResizableStorage(
          (k) => saved[k],
          (k, v) => saved[k] = v,
        );
        final commits = <List<double>>[];
        var layout = <double>[30, 70];
        final c = ResizableController(
          sidebar(),
          initial: layout,
          controlled: true,
          autoSaveId: 's',
          storage: storage,
          onChange: (e) => layout = e.value,
          onCommit: (e) => commits.add(e.value),
        )..measure(1000);
        c.beginDrag(0);
        c.drag(50);
        c.syncLayout(layout);
        c.drag(100);
        c.end();
        await Future<void>.value();
        expect(commits, isEmpty);
        c.syncLayout(layout);
        expect(commits, [
          [40, 60],
        ]);
        expect(
          ResizableController(
            sidebar(),
            autoSaveId: 's',
            storage: storage,
          ).layout,
          [40, 60],
        );
      },
    );

    test(
      'a controlled group whose owner ignores the drag completes and saves nothing',
      () {
        final commits = <List<double>>[];
        var writes = 0;
        final c = ResizableController(
          sidebar(),
          initial: [30, 70],
          controlled: true,
          autoSaveId: 's',
          storage: ResizableStorage((_) => null, (_, _) => writes++),
          onChange: (_) {},
          onCommit: (e) => commits.add(e.value),
        )..measure(1000);
        c.beginDrag(0);
        c.drag(100);
        c.end();
        c.syncLayout([30, 70]);
        c.syncLayout([50, 50]);
        expect(commits, isEmpty);
        expect(writes, 0);
      },
    );

    test('a canceled change keeps the layout', () {
      final c = ResizableController(sidebar(), onChange: (e) => e.cancel())
        ..measure(1000);
      c.resize('sidebar', const PanelSize(50));
      expect(c.layout, [30, 70]);
    });

    test('the controller collapses and expands back to the size before', () {
      final c = ResizableController(sidebar())..measure(1000);
      c.resize('sidebar', const PanelSize.pixels(400));
      expect(c.layout, [40, 60]);
      expect(c.collapse('sidebar'), isTrue);
      expect(c.isCollapsed(0), isTrue);
      expect(c.layout, [0, 100]);
      expect(c.expand('sidebar'), isTrue);
      expect(c.layout, [40, 60]);
    });

    test('a controlled layout applies once it fits the panels', () async {
      final instance = resizablePrimitive.create(
        const SdkResizableOptions.declarative(layout: [60, 40]),
      );
      addTearDown(instance.dispose);
      instance.mountPart('panel').update(const {}, const {'id': 'a'}, const {});
      instance.mountPart('panel').update(const {}, const {'id': 'b'}, const {});
      await Future<void>.delayed(Duration.zero);
      expect(instance.api.controller!.layout, [60, 40]);
      instance.updateOptions(
        const SdkResizableOptions.declarative(layout: [50, 50]),
      );
      expect(instance.api.controller!.layout, [50, 50]);
    });

    test('pixel bounds hold as the group shrinks, with the resize reason', () {
      final reasons = <ResizeReason>[];
      final c = ResizableController(const [
        ResizablePanel('a', initial: PanelSize(30), min: PanelSize.pixels(300)),
        ResizablePanel('b'),
      ], onChange: (e) => reasons.add(e.reason));
      c.measure(1000);
      c.measure(600);
      expect(c.layout, [50, 50]);
      expect(reasons.first, ResizeReason.resize);
    });
  });
}
