import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('safe links keep relative addresses and ordinary schemes', () {
    for (final href in [
      '',
      '#part',
      '/reports/1',
      '../a:b',
      '?at=12:30',
      '//example.com/a',
      'reports/2026',
      'http://example.com',
      'HTTPS://example.com',
      'mailto:ada@example.com',
      'tel:+123',
      'sms:+123',
      'my-app://reports/1',
      ' my-app:reports',
      'javascripts:a',
      'reports?next=javascript:a',
    ]) {
      expect(safeHref(href), href);
    }
    expect(safeHref(null), isNull);
  });

  test('safe links refuse schemes that run script or carry a page', () {
    for (final href in [
      'javascript:void(0)',
      ' JavaScript:void(0)',
      '\u0001javascript:void(0)',
      'java\nscript:void(0)',
      '\tjava\tscript\r:void(0)',
      'data:text/html,a',
      ' DA\nTA:text/html,a',
      'vbscript:a',
      '\u001f VBScript\r:a',
    ]) {
      expect(safeHref(href), isNull, reason: href);
    }
  });
}
