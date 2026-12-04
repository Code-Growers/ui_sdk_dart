import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'resizable panels register, resize by key and drag, and collapse',
    () async {
      final commits = <List<double>>[];
      final instance = resizablePrimitive.create(
        SdkResizableOptions.declarative(
          onLayoutCommit: (change) => commits.add(change.value),
        ),
      );
      addTearDown(instance.dispose);
      final parts = instance.parts;
      expect(
        parts.handle.resolve(0).disabled,
        isTrue,
        reason: 'No panels yet.',
      );
      instance.mountPart('panel').update(const {}, const {
        'id': 'nav',
        'defaultSize': 30,
        'minSize': 20,
        'collapsible': true,
        'collapsedSize': 0,
      }, const {});
      instance.mountPart('panel').update(const {}, const {
        'id': 'main',
      }, const {});
      await Future<void>.delayed(Duration.zero);
      parts.root.resolve(null).measure(1000);
      expect(instance.context.state, [30, 70]);
      expect(parts.panel.resolve(const ResizablePanelProps('nav')).size, 30);

      var handle = parts.handle.resolve(0);
      expect((handle.controls, handle.min, handle.disabled), ('nav', 0, false));
      expect(handle.key('ArrowRight'), isTrue);
      handle.end();
      expect(instance.api.controller!.layout.first, 31);
      expect(commits.last.first, 31);

      handle = parts.handle.resolve(0);
      expect(handle.start(), isTrue);
      expect(handle.drag(90), isTrue);
      handle.end();
      expect(instance.api.controller!.layout.first, closeTo(40, 0.01));

      expect(parts.handle.resolve(0).toggle(), isTrue);
      expect(
        parts.panel.resolve(const ResizablePanelProps('nav')).collapsed,
        isTrue,
      );
      instance.context.setFormDisabled(true);
      expect(parts.handle.resolve(0).key('ArrowRight'), isFalse);
    },
  );
}
