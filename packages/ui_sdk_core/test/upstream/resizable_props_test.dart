import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream resizable-props.test.ts cases that change a
/// mounted panel's size props. The Jaspr renderer syncs panel props before it
/// measures, so a change of props and space applies in that order here.
typedef _Instance =
    PrimitiveInstance<
      SdkResizableOptions,
      List<double>,
      ResizableApi,
      ResizableParts
    >;

Future<void> _tick() => Future<void>.delayed(Duration.zero);

class _Group {
  _Group(
    SdkResizableOptions options,
    Map<String, Object?> a, {
    double space = 100,
  }) : instance = resizablePrimitive.create(options) {
    this.a.update(const {}, a, const {});
    b.update(const {}, const {'id': 'b'}, const {});
    _space = space;
  }
  final _Instance instance;
  late final a = instance.mountPart('panel');
  late final b = instance.mountPart('panel');
  late double _space;
  Future<void> ready() async {
    await _tick();
    measure(_space);
  }

  void measure(double space) =>
      instance.parts.root.resolve(null).measure(space);
  ResizableController get controller => instance.api.controller!;
  List<double> get layout => controller.layout;
  ResizableHandleState get handle => instance.parts.handle.resolve(0);
}

void main() {
  test(
    'a panel whose minimum grows past its size while mounted grows to it',
    () async {
      final g = _Group(const SdkResizableOptions.declarative(), {
        'id': 'a',
        'defaultSize': 20,
        'minSize': 10,
      });
      addTearDown(g.instance.dispose);
      await g.ready();
      expect(g.layout, [20, 80]);
      g.a.update(const {}, {'id': 'a', 'defaultSize': 20, 'minSize': 40}, {});
      await _tick();
      expect(g.layout, [40, 60]);
      expect(g.handle.min, 40);
    },
  );

  test(
    'a controlled layout is asked to grow a panel whose minimum grows past it',
    () async {
      final changes = <ValueChange<List<double>, ResizeReason>>[];
      final g = _Group(
        SdkResizableOptions.declarative(
          layout: const [20, 80],
          onLayoutChange: changes.add,
        ),
        {'id': 'a', 'minSize': 10},
      );
      addTearDown(g.instance.dispose);
      await g.ready();
      g.a.update(const {}, {'id': 'a', 'minSize': 40}, {});
      await _tick();
      expect(changes.map((c) => [c.value, c.reason]), [
        [
          [40.0, 60.0],
          ResizeReason.resize,
        ],
      ]);
    },
  );

  test(
    'a controlled owner that ignores a bounds resize can still be asked for a later one',
    () async {
      final changes = <ValueChange<List<double>, ResizeReason>>[];
      final g = _Group(
        SdkResizableOptions.declarative(
          layout: const [20, 80],
          onLayoutChange: changes.add,
        ),
        {'id': 'a', 'minSize': 10},
      );
      addTearDown(g.instance.dispose);
      await g.ready();
      g.a.update(const {}, {'id': 'a', 'minSize': 40}, {});
      await _tick();
      g.a.update(const {}, {'id': 'a', 'minSize': 10}, {});
      await _tick();
      changes.clear();
      g.controller.resize('a', const PanelSize(40));
      expect(changes.map((c) => [c.value, c.reason]), [
        [
          [40.0, 60.0],
          ResizeReason.imperative,
        ],
      ]);
    },
  );

  test(
    'bounds that change on two panels in one render ask a controlled owner once, after the render',
    () async {
      final changes = <ValueChange<List<double>, ResizeReason>>[];
      final g = _Group(
        SdkResizableOptions.declarative(
          layout: const [20, 80],
          onLayoutChange: changes.add,
        ),
        {'id': 'a', 'minSize': 10},
      );
      addTearDown(g.instance.dispose);
      await g.ready();
      g.a.update(const {}, {'id': 'a', 'minSize': 40}, {});
      g.b.update(const {}, {'id': 'b', 'maxSize': 50}, {});
      expect(changes, isEmpty);
      await _tick();
      expect(changes.map((c) => [c.value, c.reason]), [
        [
          [50.0, 50.0],
          ResizeReason.resize,
        ],
      ]);
    },
  );

  test(
    "a group that shrinks as a panel's pixel minimum changes fits the new minimum to the new size",
    () async {
      final g = _Group(const SdkResizableOptions.declarative(), {
        'id': 'a',
        'defaultSize': 40,
        'minSize': '300px',
      }, space: 1000);
      addTearDown(g.instance.dispose);
      await g.ready();
      expect(g.layout, [40, 60]);
      g.a.update(const {}, {
        'id': 'a',
        'defaultSize': 40,
        'minSize': '100px',
      }, {});
      await _tick();
      g.measure(500);
      expect(g.layout, [40, 60]);
      expect(g.handle.min, 20);
    },
  );

  test(
    'a collapsed panel whose collapsedSize changes while mounted takes the new size',
    () async {
      final a = {
        'id': 'a',
        'defaultSize': 40,
        'minSize': 20,
        'collapsible': true,
        'collapsedSize': 0,
      };
      final g = _Group(const SdkResizableOptions.declarative(), a);
      addTearDown(g.instance.dispose);
      await g.ready();
      g.controller.collapse('a');
      expect(g.layout, [0, 100]);
      g.a.update(const {}, {...a, 'collapsedSize': 10}, {});
      await _tick();
      expect(g.layout, [10, 90]);
    },
  );

  _Group dragging(SdkResizableOptions options) =>
      _Group(options, {'id': 'a', 'defaultSize': 20, 'minSize': 10});

  test(
    'a bounds change during a drag the owner cancels keeps the uncontrolled layout',
    () async {
      final g = dragging(
        SdkResizableOptions.declarative(onLayoutChange: (e) => e.cancel()),
      );
      addTearDown(g.instance.dispose);
      await g.ready();
      expect(g.handle.start(), isTrue);
      g.a.update(const {}, {'id': 'a', 'defaultSize': 20, 'minSize': 40}, {});
      await _tick();
      expect(g.layout, [20, 80]);
      g.handle.end();
      expect(g.layout, [20, 80]);
    },
  );

  test(
    "a bounds change during a drag fits the next move and the drag's end, asking the owner each time",
    () async {
      final changes = <ValueChange<List<double>, ResizeReason>>[];
      final commits = <ValueChange<List<double>, ResizeReason>>[];
      final g = dragging(
        SdkResizableOptions.declarative(
          onLayoutChange: changes.add,
          onLayoutCommit: commits.add,
        ),
      );
      addTearDown(g.instance.dispose);
      await g.ready();
      expect(g.handle.start(), isTrue);
      g.a.update(const {}, {'id': 'a', 'defaultSize': 20, 'minSize': 40}, {});
      await _tick();
      expect(changes, isEmpty);
      g.handle.drag(5);
      expect(g.layout, [40, 60]);
      expect(
        [changes.last.value, changes.last.reason],
        [
          [40.0, 60.0],
          ResizeReason.drag,
        ],
      );
      g.a.update(const {}, {'id': 'a', 'defaultSize': 20, 'minSize': 50}, {});
      await _tick();
      g.handle.end();
      expect(g.layout, [50, 50]);
      expect(
        [changes.last.value, changes.last.reason],
        [
          [50.0, 50.0],
          ResizeReason.drag,
        ],
      );
      expect(commits.map((c) => [c.value, c.reason]), [
        [
          [50.0, 50.0],
          ResizeReason.drag,
        ],
      ]);
    },
  );

  test(
    "space that changes a pixel minimum during a drag fits at the drag's end",
    () async {
      final changes = <ValueChange<List<double>, ResizeReason>>[];
      final g = _Group(
        SdkResizableOptions.declarative(onLayoutChange: changes.add),
        {'id': 'a', 'defaultSize': 20, 'minSize': '100px'},
        space: 1000,
      );
      addTearDown(g.instance.dispose);
      await g.ready();
      expect(g.layout, [20, 80]);
      expect(g.handle.start(), isTrue);
      g.measure(250);
      expect(g.layout, [20, 80]);
      g.handle.end();
      expect(g.layout, [40, 60]);
      expect(
        [changes.last.value, changes.last.reason],
        [
          [40.0, 60.0],
          ResizeReason.drag,
        ],
      );
    },
  );

  test(
    "a group that grows as a panel's pixel minimum changes fits the new minimum to the new size",
    () async {
      final g = _Group(const SdkResizableOptions.declarative(), {
        'id': 'a',
        'defaultSize': 40,
        'minSize': '100px',
      }, space: 500);
      addTearDown(g.instance.dispose);
      await g.ready();
      g.a.update(const {}, {
        'id': 'a',
        'defaultSize': 40,
        'minSize': '300px',
      }, {});
      await _tick();
      g.measure(1000);
      expect(g.layout, [40, 60]);
      expect(g.handle.min, 30);
    },
    skip:
        'GAP: renderers sync panel props before measuring, so the new pixel '
        'minimum resolves against the old, smaller space first.',
  );

  test("a render that keeps a panel's size props measures nothing", () async {
    final g = _Group(const SdkResizableOptions.declarative(), {
      'id': 'a',
      'defaultSize': 40,
      'minSize': '100px',
    }, space: 250);
    addTearDown(g.instance.dispose);
    await g.ready();
    final panels = g.controller.panels;
    var notified = 0;
    g.controller.addListener(() => notified++);
    g.a.update(const {}, {
      'id': 'a',
      'defaultSize': 40,
      'minSize': '100px',
    }, {});
    g.b.update(const {}, {'id': 'b'}, {});
    await _tick();
    expect(identical(g.controller.panels, panels), isTrue);
    expect(notified, 0);
    expect(g.layout, [40, 60]);
  });

  test(
    'disabling a group as its drag ends on new bounds commits and saves once',
    () async {
      final saved = <String, String>{};
      var writes = 0;
      final storage = ResizableStorage((k) => saved[k], (k, v) {
        writes++;
        saved[k] = v;
      });
      final commits = <List<double>>[];
      SdkResizableOptions options({bool disabled = false}) =>
          SdkResizableOptions.declarative(
            autoSaveId: 'editor',
            storage: storage,
            disabled: disabled,
            onLayoutCommit: (e) => commits.add(e.value),
          );
      final g = dragging(options());
      addTearDown(g.instance.dispose);
      await g.ready();
      expect(g.handle.start(), isTrue);
      g.handle.drag(5);
      g.a.update(const {}, {'id': 'a', 'defaultSize': 20, 'minSize': 40}, {});
      await _tick();
      g.instance.updateOptions(options(disabled: true));
      expect(g.layout, [40, 60]);
      expect(commits, [
        [40, 60],
      ]);
      expect(writes, 1);
    },
  );

  test(
    'a handle disabled mid-drag stops following the pointer, like a disabled group',
    () {
      final commits = <List<double>>[];
      final c = ResizableController(
        const [ResizablePanel('a'), ResizablePanel('b')],
        initial: [50, 50],
        onCommit: (e) => commits.add(e.value),
      );
      c.measure(100);
      expect(c.beginDrag(0), isTrue);
      c.drag(10);
      expect(c.layout, [60, 40]);
      c.setHandleDisabled(0, true);
      expect(c.drag(30), isFalse);
      expect(c.layout, [60, 40]);
      expect(c.dragging, isNull);
      expect(commits, [
        [60, 40],
      ]);
      c.end();
      expect(commits, hasLength(1));
      expect(c.locked(0), isTrue);
      expect(c.beginDrag(0), isFalse);
      c.setHandleDisabled(0, false);
      expect(c.beginDrag(0), isTrue);
    },
  );
}
