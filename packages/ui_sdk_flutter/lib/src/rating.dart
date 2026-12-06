import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'controller_view.dart';
import 'radio.dart';

/// Chooses a rating such as a number of stars, including half steps.
class SdkRating extends StatelessWidget {
  const SdkRating({
    super.key,
    this.required = false,
    this.requiredMessage = "Choose an option.",
    required this.label,
    required this.controller,
    required this.itemBuilder,
    this.valueLabel = defaultRatingLabel,
  }) : starBuilder = null;
  const SdkRating.stars({
    super.key,
    this.required = false,
    this.requiredMessage = "Choose an option.",
    required this.label,
    required this.controller,
    required this.starBuilder,
    this.valueLabel = defaultRatingLabel,
  }) : itemBuilder = null;
  final Widget Function(RatingItemState star)? starBuilder;
  final String label, requiredMessage;
  final bool required;
  final RatingController controller;
  final String Function(double, int) valueLabel;
  final Widget Function(double score, double fill, bool focused)? itemBuilder;
  @override
  Widget build(BuildContext context) => ControllerView<double?>(
    controller: controller,
    bindObservation: controller.readOnly
        ? (binding, registry) => binding.bind(
            registry,
            controller,
            component: 'rating',
            key: 'value',
            action: 'setValue',
            label: label,
            read: () => controller.value,
            write: controller.setValue,
            locked: () => true,
          )
        : null,
    builder: () {
      if (controller.readOnly) {
        return ExcludeFocus(
          child: IgnorePointer(
            child: Semantics(
              image: true,
              label: valueLabel(controller.value ?? 0, controller.max),
              child: ExcludeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 1; i <= controller.max; i++)
                      starBuilder?.call(controller.itemState(i)) ??
                          itemBuilder!(i.toDouble(), controller.fill(i), false),
                  ],
                ),
              ),
            ),
          ),
        );
      }
      return MouseRegion(
        onExit: (_) => controller.preview(null),
        child: SdkRadioGroup<double>(
          observationComponent: 'rating',
          label: label,
          required: required,
          requiredMessage: requiredMessage,
          controller: controller.radio,
          itemLabel: (v) => valueLabel(v, controller.max),
          layoutBuilder: starBuilder == null
              ? null
              : (radio) => [
                  for (var i = 1; i <= controller.max; i++)
                    Stack(
                      children: [
                        ExcludeSemantics(
                          child: starBuilder!(controller.itemState(i)),
                        ),
                        Positioned.fill(
                          child: Row(
                            children: [
                              for (final value in ratingItemValues(
                                i,
                                step: controller.step,
                              ))
                                Expanded(child: radio(value)),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
          itemBuilder: (score, checked, focused) => MouseRegion(
            onEnter: (_) => controller.preview(score),
            child: starBuilder == null
                ? itemBuilder!(score, controller.fill(score.ceil()), focused)
                : const SizedBox.expand(),
          ),
        ),
      );
    },
  );
}
