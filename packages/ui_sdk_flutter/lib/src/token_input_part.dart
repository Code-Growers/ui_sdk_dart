import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'primitive.dart';
import 'token_input.dart';

/// Hosts a typed [tokenInputPrimitive]: its editable text with inline
/// tokens, history, clipboard and submit shortcut as in [SdkTokenInput].
class SdkTokenInputPart extends StatelessWidget {
  const SdkTokenInputPart({
    super.key,
    this.tokenBuilder,
    this.removeIcon,
    this.getTokenDescription = describeInputToken,
    this.plainText = false,
  });

  final Widget Function(InputToken token)? tokenBuilder;
  final Widget? removeIcon;
  final String Function(InputToken token) getTokenDescription;
  final bool plainText;

  @override
  Widget build(BuildContext context) {
    final api = tokenInputPrimitive.of(context).api, options = api.options;
    return SdkTokenInput(
      label: options.label,
      controller: api.controller,
      placeholder: options.placeholder,
      required: options.required,
      onSubmit: options.onSubmit,
      submitShortcut: options.submitShortcut,
      readOnly: options.readOnly,
      disabled: api.disabled,
      tokenBuilder: tokenBuilder,
      removeIcon: removeIcon,
      getTokenDescription: getTokenDescription,
      plainText: plainText,
      observe: false,
    );
  }
}
