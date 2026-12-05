// Ported from upstream packages/core/test/scroll-picker.test.ts. The
// bindScrollPicker cases run against a real layout in
// packages/ui_sdk_jaspr/test/scroll_picker_browser_test.dart.
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  group('pickerPosition', () {
    const centers = [20.0, 60.0, 100.0, 140.0];

    test('is the index of the option whose center it is', () {
      expect(pickerPosition(centers, 20), 0);
      expect(pickerPosition(centers, 100), 2);
      expect(pickerPosition(centers, 140), 3);
    });

    test('is fractional between two centers', () {
      expect(pickerPosition(centers, 80), 1.5);
      expect(pickerPosition(centers, 70), 1.25);
    });

    test('carries on at the spacing of the last two past either end', () {
      expect(pickerPosition(centers, 0), -0.5);
      expect(pickerPosition(centers, 160), 3.5);
    });

    test('follows options of different sizes', () {
      expect(pickerPosition([10, 40, 120], 80), 1.5);
    });

    test('is 0 with fewer than two options', () {
      expect(pickerPosition([], 50), 0);
      expect(pickerPosition([25], 50), 0);
    });
  });

  group('nearestEnabled', () {
    bool none(int _) => false;

    test('rounds to the nearest option', () {
      expect(nearestEnabled(1.4, 5, none), 1);
      expect(nearestEnabled(1.6, 5, none), 2);
    });

    test('stays within the options', () {
      expect(nearestEnabled(-0.8, 5, none), 0);
      expect(nearestEnabled(7, 5, none), 4);
    });

    test('skips a disabled option for the closer neighbor', () {
      bool disabled(int index) => index == 2;
      expect(nearestEnabled(2.2, 5, disabled), 3);
      expect(nearestEnabled(1.8, 5, disabled), 1);
    });

    test('skips several disabled options', () {
      bool disabled(int index) => index >= 2;
      expect(nearestEnabled(4, 5, disabled), 1);
    });

    test('is -1 when every option is disabled', () {
      expect(nearestEnabled(1, 3, (_) => true), -1);
    });
  });
}
