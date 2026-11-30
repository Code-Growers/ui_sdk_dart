import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'controller_view.dart';
import 'radio.dart';

class SdkRating extends StatelessComponent {
  const SdkRating({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    required this.itemBuilder,
    this.name,
    this.form,
    this.required = false,
    this.valueLabel = defaultRatingLabel,
  }) : starBuilder = null;
  const SdkRating.stars({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    required this.starBuilder,
    this.name,
    this.form,
    this.required = false,
    this.valueLabel = defaultRatingLabel,
  }) : itemBuilder = null;
  final Component Function(RatingItemState star)? starBuilder;
  final String id, label;
  final RatingController controller;
  final String? name, form;
  final bool required;
  final String Function(double, int) valueLabel;

  /// Receives the selectable score (one per fractional segment) and the star's fill.
  final Component Function(double score, double fill)? itemBuilder;
  @override
  Component build(BuildContext context) => ControllerView<double?>(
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
      Component star(int i, [Component Function(double)? radio]) {
        final state = controller.itemState(i),
            scores = ratingItemValues(i, step: controller.step);
        return span(
          attributes: {
            'data-slot': 'rating-item',
            'style':
                'position:relative;display:inline-block;--rating-fill:${state.fill}',
            if (state.fill == 1) 'data-filled': '',
            if (state.fill > 0 && state.fill < 1) 'data-partial': '',
            if (state.checked) 'data-checked': '',
            if (state.highlighted) 'data-highlighted': '',
            if (state.disabled) 'data-disabled': '',
            if (state.readOnly) 'inert': '',
          },
          [
            starBuilder?.call(state) ?? itemBuilder!(i.toDouble(), state.fill),
            if (radio != null)
              for (final (index, score) in scores.indexed)
                span(
                  attributes: {
                    'style':
                        'position:absolute;inset-block:0;inset-inline-start:${index * 100 / scores.length}%;width:${100 / scores.length}%',
                    'data-slot': 'rating-radio',
                  },
                  [radio(score)],
                ),
          ],
        );
      }

      if (controller.readOnly)
        return div(
          id: id,
          attributes: {
            'role': 'img',
            'aria-label': valueLabel(controller.value ?? 0, controller.max),
          },
          [
            for (var i = 1; i <= controller.max; i++) star(i),
            if (controller.value case final double v when name != null)
              input(
                type: InputType.hidden,
                name: name,
                value: v == v.roundToDouble()
                    ? v.toInt().toString()
                    : v.toString(),
                disabled: controller.radio.disabled,
                attributes: {if (form != null) 'form': form!},
              ),
          ],
        );
      return div(
        events: {'pointerleave': (_) => controller.preview(null)},
        [
          SdkRadioGroup<double>(
            observationComponent: 'rating',
            id: id,
            label: label,
            controller: controller.radio,
            name: name,
            form: form,
            required: required,
            serialize: (v) =>
                v == v.roundToDouble() ? v.toInt().toString() : v.toString(),
            itemLabel: (v) => valueLabel(v, controller.max),
            onItemEnter: controller.preview,
            inputAttributes: starBuilder == null
                ? const {}
                : const {
                    'style':
                        'opacity:0;position:absolute;inset:0;width:100%;height:100%;margin:0',
                  },
            layoutBuilder: starBuilder == null
                ? null
                : (radio) => [
                    for (var i = 1; i <= controller.max; i++) star(i, radio),
                  ],
            itemBuilder: (score, checked) => starBuilder == null
                ? itemBuilder!(score, controller.fill(score.ceil()))
                : span(
                    attributes: {
                      'aria-hidden': 'true',
                      'style': 'position:absolute;inset:0;pointer-events:none',
                    },
                    [],
                  ),
          ),
        ],
      );
    },
  );
}
