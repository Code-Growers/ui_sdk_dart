import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';

extension Remount on ClientTester {
  /// Unmounts the current root component, if any, and mounts [component].
  void remount(Component component) {
    binding.detachRootComponent();
    pumpComponent(component);
  }
}
