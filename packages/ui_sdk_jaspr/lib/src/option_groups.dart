import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

Map<String, String> optionSelectionAttributes(
  SelectOption option,
  bool selected,
) => {
  'aria-selected': '${option is SelectAllOption ? option.checked : selected}',
  if (option is SelectAllOption) ...{
    'data-slot': 'select-all',
    'aria-checked': option.indeterminate ? 'mixed' : '${option.checked}',
    if (option.checked)
      'data-checked': ''
    else if (option.indeterminate)
      'data-indeterminate': ''
    else
      'data-unchecked': '',
    if (option.disabled) 'data-disabled': '',
  },
};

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
