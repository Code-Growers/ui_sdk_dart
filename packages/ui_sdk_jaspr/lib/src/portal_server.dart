import 'package:jaspr/jaspr.dart';

/// On the server the panel renders inline, ready for hydration on the client.
class SdkPortal extends StatelessComponent {
  const SdkPortal({
    super.key,
    this.container,
    required this.child,
    this.onMount,
  });
  final String? container;
  final Component child;
  final void Function()? onMount;
  @override
  Component build(BuildContext context) => child;
}
