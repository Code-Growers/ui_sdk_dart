import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'control.dart';
import 'primitive.dart' show SdkObservationScope, SdkObservationRow;
import 'field.dart' show SdkFieldSet;

enum SdkButtonType { button, submit, reset }

class SdkButton extends StatefulWidget {
  const SdkButton({
    super.key,
    this.action,
    this.type = SdkButtonType.button,
    required this.builder,
    this.disabled = false,
    this.focusableWhenDisabled = false,
    this.pendingAnnouncement = 'Loading',
    this.observationLabel,
    this.offLimits = false,
    this.confirm,
  });
  final FutureOr<void> Function()? action;
  final SdkButtonType type;
  final Widget Function(ButtonAction) builder;
  final bool disabled, focusableWhenDisabled;
  final String pendingAnnouncement;
  final String? observationLabel, confirm;
  final bool offLimits;
  @override
  State<SdkButton> createState() => _ButtonState();
}

class _ButtonState extends State<SdkButton> {
  final action = ButtonAction();
  final observation = ButtonObservationBinding();
  Timer? announcement;
  bool announced = false;
  void refresh() {
    if (!mounted) return;
    announcement?.cancel();
    announced = false;
    if (action.pending && widget.pendingAnnouncement.isNotEmpty) {
      announcement = Timer(const Duration(seconds: 1), () {
        setState(() => announced = true);
      });
    }
    setState(() {});
  }

  @override
  void dispose() {
    observation.dispose();
    announcement?.cancel();
    super.dispose();
  }

  FutureOr<void> pressButton() {
    final result = widget.action?.call();
    final form = Form.maybeOf(context);
    switch (widget.type) {
      case SdkButtonType.button:
        break;
      case SdkButtonType.submit:
        if (form?.validate() == true) form!.save();
      case SdkButtonType.reset:
        form?.reset();
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final disabled = widget.disabled || SdkFieldSet.disabledOf(context);
    bool canPress() =>
        mounted &&
        !disabled &&
        !action.running &&
        (widget.action != null || widget.type != SdkButtonType.button);
    final row = SdkObservationRow.of(context);
    observation.bind(
      SdkObservationScope.of(context),
      label: widget.observationLabel,
      resolveRow: () => row == null || row.isEmpty ? null : row,
      available: canPress,
      press: () async {
        if (!canPress()) return false;
        await action.press(pressButton, changed: refresh);
        return action.error == null;
      },
      read: () => {'pending': action.pending, 'disabled': disabled},
      confirm: widget.confirm,
      offLimits: widget.offLimits,
    );
    return Semantics(
      liveRegion: announced,
      hint: announced ? widget.pendingAnnouncement : null,
      child: SdkActionControl(
        button: true,
        focusableWhenDisabled: widget.focusableWhenDisabled || action.pending,
        activate: disabled || action.pending
            ? null
            : () => action.press(pressButton, changed: refresh),
        child: widget.builder(action),
      ),
    );
  }
}
