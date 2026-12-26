import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart' show PrimitiveContext;

/// Carries the marks of a typed primitive to the controls its hosting part
/// renders and observes for it, like a menubar's menus.
class HostPrivacy extends InheritedComponent {
  const HostPrivacy({super.key, required this.host, required super.child});
  final PrimitiveContext<Object?, Object?> host;

  static PrimitiveContext<Object?, Object?>? of(BuildContext context) =>
      context.dependOnInheritedComponentOfExactType<HostPrivacy>()?.host;

  @override
  bool updateShouldNotify(HostPrivacy old) => old.host != host;
}
