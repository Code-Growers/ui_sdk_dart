import 'primitive.dart' show SdkObservationScope;
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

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
  void refresh() => setState(() {});
  @override
  void initState() {
    super.initState();
    component.controller.addListener(refresh);
  }

  @override
  void didUpdateComponent(ControllerView<T> old) {
    super.didUpdateComponent(old);
    if (old.controller != component.controller) {
      old.controller.removeListener(refresh);
      component.controller.addListener(refresh);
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
