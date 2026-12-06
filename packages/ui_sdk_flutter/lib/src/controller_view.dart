import 'primitive.dart' show SdkObservationScope;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Rebuilds when its controller changes and can register the controller for
/// agent observation.
class ControllerView<T> extends StatefulWidget {
  const ControllerView({
    super.key,
    required this.controller,
    required this.builder,
    this.bindObservation,
  });
  final void Function(ValueObservationBinding<T>, ObservationRegistry?)?
  bindObservation;
  final ControllerNotifications controller;
  final Widget Function() builder;
  @override
  State<ControllerView<T>> createState() => _ControllerViewState<T>();
}

class _ControllerViewState<T> extends State<ControllerView<T>> {
  ValueObservationBinding<T>? observation;
  bool refreshQueued = false;
  void refresh() {
    // Removing an open popup can notify its overlay while Flutter is
    // finalizing the tree. Surviving views still need the closed state.
    if (SchedulerBinding.instance.schedulerPhase !=
        SchedulerPhase.persistentCallbacks) {
      setState(() {});
      return;
    }
    if (refreshQueued) return;
    refreshQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      refreshQueued = false;
      if (mounted) setState(() {});
    });
  }

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(refresh);
  }

  @override
  void didUpdateWidget(ControllerView<T> old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(refresh);
      widget.controller.addListener(refresh);
    }
  }

  @override
  void dispose() {
    observation?.dispose();
    widget.controller.removeListener(refresh);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bind = widget.bindObservation;
    if (bind != null) {
      bind(
        observation ??= ValueObservationBinding<T>(),
        SdkObservationScope.of(context, placement: observation),
      );
    } else {
      observation?.dispose();
      observation = null;
    }
    return widget.builder();
  }
}
