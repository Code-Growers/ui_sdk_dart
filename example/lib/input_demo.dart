import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class InputDemo extends StatefulComponent {
  const InputDemo({super.key});
  @override
  State<InputDemo> createState() => _InputState();
}

class _InputState extends State<InputDemo> {
  final files = BrowserFileInputController(
    accept: ".txt,.csv",
    multiple: true,
    maxFiles: 3,
  );
  final quantity = NumberInputController(
    initial: 3,
    min: 0,
    max: 20,
    wheel: true,
  );
  final otp = OtpController();
  final title = InputController();
  @override
  Component build(BuildContext context) => form(
    id: 'release-form',
    events: {'submit': (e) => e.preventDefault()},
    [
      SdkField(
        id: 'release-title',
        label: 'Release title',
        name: 'title',
        required: true,
        description: 'Used in the release notes.',
        error: 'Enter a title.',
        builder: (field) => field.input(title),
      ),
      h2([.text('File Input')]),
      SdkFileInput(
        controller: files,
        id: 'release-attachments',
        label: 'Release attachments',
        name: 'attachments',
        pickLabel: 'Choose text or CSV files',
      ),
      h2([.text('Number Input')]),
      SdkNumberScrubArea(
        controller: quantity,
        child: Component.text('Drag to adjust quantity'),
      ),
      SdkNumberInput(
        controller: quantity,
        id: 'release-quantity',
        label: 'Quantity',
        name: 'quantity',
      ),
      h2([.text('OTP Input')]),
      label(attributes: {'for': 'release-code'}, [.text('Verification code')]),
      br(),
      SdkOtpInput(
        id: 'release-code',
        label: 'Verification code',
        name: 'code',
        controller: otp,
      ),
      br(),
      button(type: ButtonType.submit, [.text('Validate')]),
      button(type: ButtonType.reset, [.text('Reset')]),
    ],
  );
}
