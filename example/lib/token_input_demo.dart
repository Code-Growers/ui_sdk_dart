import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class TokenInputDemo extends StatefulComponent {
  const TokenInputDemo({super.key});
  @override
  State<TokenInputDemo> createState() => _Demo();
}

class _Demo extends State<TokenInputDemo> {
  final controller = TokenInputController(
    initial: [
      const TokenText('Review with '),
      const InputToken(type: 'person', value: 'ada', label: 'Ada'),
    ],
  );
  late final menu = TriggerMenuController(controller, const [
    TriggerDefinition(
      '@',
      type: 'person',
      items: [SelectOption('ada', 'Ada'), SelectOption('grace', 'Grace')],
    ),
  ]);
  @override
  void dispose() {
    menu.dispose();
    super.dispose();
  }

  @override
  Component build(BuildContext context) => div([
    p([.text("Type @ to mention a reviewer.")]),
    SdkTriggerMenu(
      id: 'build-message',
      label: 'Review message',
      controller: menu,
      name: 'message',
    ),
    button(
      type: ButtonType.button,
      onClick: () => controller.insert([
        const InputToken(type: 'file', value: 'build.log', label: 'Build log'),
      ]),
      [.text('Insert build log')],
    ),
  ]);
}
