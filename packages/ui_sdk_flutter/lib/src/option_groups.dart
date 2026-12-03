import 'dart:ui' show SemanticsRole;

import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

List<Widget> renderOptionGroups(
  Iterable<SelectOption> options,
  Widget Function(SelectOption) render, {
  Axis axis = Axis.vertical,
  SemanticsRole? groupRole,
}) => [
  for (final group in optionGroups(options))
    if (group.label case final label?)
      Semantics(
        container: true,
        role: groupRole,
        explicitChildNodes: true,
        label: label,
        child: Flex(
          direction: axis,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(child: Text(label)),
            ...group.options.map(render),
          ],
        ),
      )
    else
      ...group.options.map(render),
];
