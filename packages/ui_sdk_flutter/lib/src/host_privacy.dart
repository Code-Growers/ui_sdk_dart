import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart' show PrimitiveContext;

/// Carries the marks of a typed primitive to the controls its hosting part
/// renders and observes for it, like a menubar's menus.
class HostPrivacy extends InheritedWidget {
  const HostPrivacy({super.key, required this.host, required super.child});
  final PrimitiveContext<Object?, Object?> host;

  static PrimitiveContext<Object?, Object?>? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HostPrivacy>()?.host;

  @override
  bool updateShouldNotify(HostPrivacy old) => old.host != host;
}

/// Tells a date picker's calendar that agents see the picker, so its month and
/// year selects are registered although the calendar itself isn't.
class PickerPeriods extends InheritedWidget {
  const PickerPeriods({super.key, required this.observe, required super.child});
  final bool observe;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PickerPeriods>()?.observe ==
      true;

  @override
  bool updateShouldNotify(PickerPeriods old) => old.observe != observe;
}
