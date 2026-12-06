import 'client_render.dart';

import 'dart:async';

import 'primitive.dart' show SdkObservationScope;

import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

bool _unmountingPopup = false;

/// Finish the session synchronously. Views listening to its close, including
/// surviving triggers, can rebuild once Jaspr unlocks the component tree.
void unmountPopupController(DialogController<dynamic, dynamic> controller) {
  final previous = _unmountingPopup;
  _unmountingPopup = true;
  try {
    controller.unmount();
  } finally {
    _unmountingPopup = previous;
  }
}

class ControllerView<T> extends StatefulComponent {
  const ControllerView({
    super.key,
    required this.controller,
    required this.builder,
    this.bindObservation,
  });
  final void Function(ValueObservationBinding<T>, ObservationRegistry?)?
  bindObservation;
  final ControllerNotifications controller;
  final Component Function() builder;
  @override
  State<ControllerView<T>> createState() => _ControllerViewState<T>();
}

class _ControllerViewState<T> extends State<ControllerView<T>> {
  ValueObservationBinding<T>? observation;
  bool refreshQueued = false;
  void refresh() {
    if (!_unmountingPopup || !kIsWeb) {
      setState(() {});
      return;
    }
    if (refreshQueued) return;
    refreshQueued = true;
    scheduleMicrotask(() {
      refreshQueued = false;
      if (mounted) setState(() {});
    });
  }

  @override
  void initState() {
    super.initState();
    if (rendersOnClient(context)) component.controller.addListener(refresh);
  }

  @override
  void didUpdateComponent(ControllerView<T> old) {
    super.didUpdateComponent(old);
    if (old.controller != component.controller) {
      old.controller.removeListener(refresh);
      if (rendersOnClient(context)) component.controller.addListener(refresh);
    }
  }

  @override
  void dispose() {
    observation?.dispose();
    component.controller.removeListener(refresh);
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final bind = component.bindObservation;
    if (bind != null) {
      bind(
        observation ??= ValueObservationBinding<T>(),
        SdkObservationScope.of(context, placement: observation),
      );
    } else {
      observation?.dispose();
      observation = null;
    }
    return component.builder();
  }
}
