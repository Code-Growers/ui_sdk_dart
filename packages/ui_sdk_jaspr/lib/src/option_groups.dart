import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

List<Component> renderOptionGroups(
  String id,
  Iterable<SelectOption> options,
  Component Function(SelectOption) render,
) => [
  for (final (i, group) in optionGroups(options).indexed)
    if (group.label case final label?)
      div(
        attributes: {
          'role': 'group',
          'data-slot': 'group',
          'aria-labelledby': '$id-group-$i',
        },
        [
          div(
            id: '$id-group-$i',
            attributes: const {'data-slot': 'group-label'},
            [.text(label)],
          ),
          ...group.options.map(render),
        ],
      )
    else
      ...group.options.map(render),
];
