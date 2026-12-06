import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of upstream file-input.test.ts cases once listed as N/A.
void main() {
  test('file keys stay the same for a file and differ between files', () {
    final png = SdkFile<Object>(
      handle: Object(),
      name: 'a.png',
      size: 10,
      type: 'image/png',
    );
    final pdf = SdkFile<Object>(
      handle: Object(),
      name: 'b.pdf',
      size: 20,
      type: 'application/pdf',
    );
    expect(fileKey(png), fileKey(png));
    expect(fileKey(png), isNot(fileKey(pdf)));
  });
}
