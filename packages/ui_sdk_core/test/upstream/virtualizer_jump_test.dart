// Port of the upstream virtualizer-jump.test.ts case for a row across the top.
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('a measured row across the top edge that grows leaves the scroller '
      'where it is', () {
    final rows = Virtualizer(
      keys: [for (var i = 0; i < 1000; i++) '$i'],
      estimate: (_) => 64,
    )..setViewport(offset: 0, extent: 400);
    addTearDown(rows.dispose);
    rows.setViewport(offset: 2540, extent: 400);
    VirtualItem across() => rows.items.firstWhere(
      (item) =>
          item.start < rows.offset && item.start + item.size > rows.offset,
    );
    final key = across().key;
    // Measured first, which may move the scroller.
    rows.measure({key: 100});
    final top = rows.offset;
    expect(across().key, key);
    rows.measure({key: 1000});
    expect(rows.offset, top);
    expect(rows.items.firstWhere((item) => item.key == key).size, 1000);
    // One that ends above the top still moves it.
    rows.setViewport(offset: 6000, extent: 400);
    rows.measure({key: 900});
    expect(rows.offset, 5900);
  });
}
