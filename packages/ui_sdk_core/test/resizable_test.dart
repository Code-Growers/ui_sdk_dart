import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'an echoed resize can be vetoed before it changes layout or commits',
    () {
      late final ResizableController c;
      var veto = true;
      final commits = <List<double>>[];
      c = ResizableController(
        const [ResizablePanel('a'), ResizablePanel('b')],
        initial: [50, 50],
        controlled: true,
        onChange: (event) {
          c.syncLayout(event.value);
          if (veto) event.cancel();
        },
        onCommit: (event) => commits.add(event.value),
      );
      expect(c.setLayout([30, 70]), false);
      expect(c.layout, [50, 50]);
      expect(commits, isEmpty);
      veto = false;
      expect(c.setLayout([30, 70]), true);
      expect(c.layout, [30, 70]);
      expect(commits, [
        [30, 70],
      ]);
    },
  );
  test(
    'imperative resize supports ids, indices, pixels and missing panels',
    () {
      final c = ResizableController(const [
        ResizablePanel('side', min: PanelSize(10), collapsible: true),
        ResizablePanel('main'),
      ]);
      expect(c.resize('side', const PanelSize.pixels(60)), false);
      c.measure(300);
      expect(c.resize('side', const PanelSize.pixels(60)), true);
      expect(c.layout, [20, 80]);
      expect(c.collapse('side'), true);
      expect(c.isCollapsed(0), true);
      expect(c.expand('side'), true);
      expect(c.layout, [20, 80]);
      expect(c.resize('missing', const PanelSize(10)), false);
      expect(c.collapse(-1), false);
    },
  );

  test(
    'stable panel ids retain proportions when reordered and share space with new panels',
    () {
      const a = ResizablePanel('a'),
          b = ResizablePanel('b'),
          c = ResizablePanel('c', initial: PanelSize(20));
      final r = ResizableController([a, b], initial: [75, 25]);
      r.replacePanels([b, c, a]);
      expect(r.layout, [20, 20, 60]);
      expect(() => r.replacePanels([c, c]), throwsArgumentError);
      expect(r.panels.map((p) => p.id), ['b', 'c', 'a']);
      r.replacePanels([a, b]);
      expect(r.layout, [75, 25]);
    },
  );
  const panes = [
    ResizablePanel(
      'a',
      initial: PanelSize(40),
      min: PanelSize(20),
      collapsible: true,
    ),
    ResizablePanel('b', initial: PanelSize(30), min: PanelSize(25)),
    ResizablePanel('c', min: PanelSize(10)),
  ];
  test(
    'a drag redistributes from the nearest panel until a locked separator',
    () {
      final commits = <List<double>>[];
      final c = ResizableController(
        panes,
        onCommit: (e) => commits.add(e.value),
      );
      c.measure(1000);
      c.beginDrag(0);
      c.drag(200);
      expect(c.layout, [60, 25, 15]);
      c.drag(150);
      expect(c.layout, [55, 25, 20]);
      expect(commits, isEmpty);
      c.end();
      expect(commits, [c.layout]);
      final locked = ResizableController(panes, disabledHandles: [1]);
      locked.measure(1000);
      locked.beginDrag(0);
      locked.drag(200);
      expect(locked.layout, [45, 25, 30]);
    },
  );
  test(
    'agent panel actions verify the target and skip repeated state changes',
    () async {
      var changes = 0;
      final controller = ResizableController(panes, onChange: (_) => changes++);
      final registry = ObservationRegistry();
      final binding = ValueObservationBinding<List<double>>();
      controller.bindObservation(binding, registry, label: 'Panes');
      addTearDown(binding.dispose);
      Future<AgentStatus> act(String action, Object item) async =>
          (await registry.act([
            AgentStep('Panes', action, [item]),
          ])).status;
      for (final target in [
        -1,
        5,
        'missing',
        [0],
        1.5,
      ]) {
        expect(await act('expand', target), AgentStatus.refused);
        expect(await act('collapse', target), AgentStatus.refused);
      }
      expect(await act('collapse', 1), AgentStatus.refused);
      expect(await act('expand', 0), AgentStatus.completed);
      expect(await act('collapse', 'a'), AgentStatus.completed);
      expect(await act('collapse', 0), AgentStatus.completed);
      expect(await act('expand', 'a'), AgentStatus.completed);
      expect(changes, 2);
    },
  );

  test('agent layouts and panel actions respect disabled handles', () async {
    final controller = ResizableController(
      panes,
      initial: [40, 30, 30],
      disabledHandles: [0],
    );
    final registry = ObservationRegistry();
    final binding = ValueObservationBinding<List<double>>();
    controller.bindObservation(binding, registry, label: 'Panes');
    addTearDown(binding.dispose);
    Future<AgentStatus> act(String action, Object argument) async =>
        (await registry.act([
          AgentStep('Panes', action, [argument]),
        ])).status;

    for (final value in [
      '20,40,40',
      '40,oops,30',
      '40,-5,65',
      '40,60',
      true,
      10,
    ]) {
      expect(await act('setLayout', value), AgentStatus.refused);
      expect(controller.layout, [40, 30, 30]);
    }
    expect(await act('setLayout', [20, 40, 40]), AgentStatus.refused);
    expect(await act('collapse', 'a'), AgentStatus.refused);
    expect(controller.layout, [40, 30, 30]);
    expect(await act('setLayout', [80, 50, 70]), AgentStatus.completed);
    expect(controller.layout, [40, 25, 35]);
    expect(await act('setLayout', '40, 28, 32'), AgentStatus.completed);
    expect(controller.layout, [40, 28, 32]);
    expect(controller.collapse('a'), true);
    expect(await act('expand', 'a'), AgentStatus.refused);
    expect(controller.expand('a'), true);
  });
  test('keyboard commit, collapse memory, RTL and veto', () {
    final c = ResizableController(
      panes,
      onChange: (e) {
        if (e.value.first > 55) e.cancel();
      },
    );
    c.key(0, 'ArrowLeft', rtl: true, shift: true);
    c.end();
    expect(c.layout.first, 50);
    c.key(0, 'End');
    c.end();
    expect(c.layout.first, 50);
    c.toggle(0);
    expect(c.isCollapsed(0), true);
    c.toggle(0);
    expect(c.layout.first, 50);
  });
  test('pixel bounds follow panel space and saved sizes survive a remount', () {
    final store = <String, String>{};
    final storage = ResizableStorage((k) => store[k], (k, v) => store[k] = v);
    const panels = [
      ResizablePanel('a', min: PanelSize.rem(5)),
      ResizablePanel('b'),
    ];
    final c = ResizableController(panels, storage: storage, autoSaveId: 'test');
    c.measure(400, rem: 20);
    c.setLayout([10, 90]);
    expect(c.layout, [25, 75]);
    final restored = ResizableController(
      panels,
      storage: storage,
      autoSaveId: 'test',
    );
    expect(restored.layout, [25, 75]);
    restored.measure(200, rem: 20);
    expect(restored.layout, [50, 50]);
  });
}
