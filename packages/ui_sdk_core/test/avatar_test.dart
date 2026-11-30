import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'cached image survives replacement and stale results cannot overwrite it',
    () {
      final events = <AvatarStatus>[];
      final c = AvatarController(onStatus: (s, _) => events.add(s))..mount();
      final a = c.sourceChanged(hasImage: true);
      c.settle(a, loaded: true);
      final b = c.sourceChanged(hasImage: true);
      expect(c.showFallback, false);
      c.settle(a, loaded: false);
      expect(c.status, AvatarStatus.loaded);
      c.settle(b, loaded: false);
      expect(c.showFallback, true);
      c.sourceChanged(hasImage: false);
      expect(c.status, AvatarStatus.idle);
      expect(events, [
        AvatarStatus.loading,
        AvatarStatus.loaded,
        AvatarStatus.error,
        AvatarStatus.idle,
      ]);
      c.dispose();
    },
  );
  test('fallback delay is measured from mount', () async {
    final c = AvatarController(delay: const Duration(milliseconds: 2));
    expect(c.showFallback, false);
    c.mount();
    await Future<void>.delayed(const Duration(milliseconds: 8));
    expect(c.showFallback, true);
    c.dispose();
  });
}
