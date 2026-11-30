import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class PaginationDemo extends StatefulComponent {
  const PaginationDemo({super.key});
  @override
  State<PaginationDemo> createState() => _DemoState();
}

class _DemoState extends State<PaginationDemo> {
  final pages = PaginationController(total: 120, initial: 5);
  @override
  Component build(BuildContext context) =>
      SdkPagination(controller: pages, label: 'Release pages');
}
