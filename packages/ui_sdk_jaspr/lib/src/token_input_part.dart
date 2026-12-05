import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'primitive.dart';
import 'token_input.dart';

/// Hosts a typed [tokenInputPrimitive]: its editable text with inline
/// tokens, history, clipboard, submit shortcut and form value as in
/// [SdkTokenInput].
class SdkTokenInputPart extends StatelessComponent {
  const SdkTokenInputPart({
    super.key,
    this.tokenBuilder,
    this.removeIcon,
    this.getTokenDescription = describeInputToken,
    this.attributes = const {},
  });

  final Component Function(InputToken token)? tokenBuilder;
  final Component? removeIcon;
  final String Function(InputToken token) getTokenDescription;
  final Map<String, String> attributes;

  @override
  Component build(BuildContext context) {
    final api = tokenInputPrimitive.of(context).api, options = api.options;
    return SdkTokenInput(
      id: api.id,
      label: options.label,
      controller: api.controller,
      placeholder: options.placeholder,
      name: options.name,
      form: options.form,
      required: options.required,
      onSubmit: options.onSubmit,
      submitShortcut: options.submitShortcut,
      readOnly: options.readOnly,
      disabled: api.disabled,
      tokenBuilder: tokenBuilder,
      removeIcon: removeIcon,
      getTokenDescription: getTokenDescription,
      attributes: attributes,
      observe: false,
    );
  }
}
