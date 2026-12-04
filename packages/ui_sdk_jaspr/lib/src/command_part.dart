import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'command.dart';
import 'primitive.dart';

/// Hosts a typed [commandPrimitive]: its search input, ranked results, pages,
/// shortcuts and actions as in [SdkCommand]. [optionBuilder] renders each
/// item, typically from the item part's state.
class SdkCommandPart extends StatelessComponent {
  const SdkCommandPart({
    super.key,
    this.optionBuilder,
    this.emptyLabel = 'No commands',
    this.backLabel = 'Back',
  });

  final Component Function(CommandItem item, bool highlighted, bool pending)?
  optionBuilder;
  final String emptyLabel, backLabel;

  @override
  Component build(BuildContext context) {
    final api = commandPrimitive.of(context).api;
    return SdkCommand(
      id: api.id,
      label: api.options.label,
      controller: api.controller,
      optionBuilder: optionBuilder,
      emptyLabel: emptyLabel,
      backLabel: backLabel,
      observe: false,
    );
  }
}
