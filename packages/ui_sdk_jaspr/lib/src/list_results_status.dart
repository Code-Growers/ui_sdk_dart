import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

class ListResultsStatus extends StatefulComponent {
  const ListResultsStatus(this.snapshot, {this.describe});

  final ListResultsAnnouncement? snapshot;
  final String? Function(ListResultsAnnouncement)? describe;

  @override
  State<ListResultsStatus> createState() => _ListResultsStatusState();
}

class _ListResultsStatusState extends State<ListResultsStatus> {
  late final announcer = ListResultsAnnouncer((text) {
    if (mounted) setState(() => message = text);
  });
  String message = '';

  void sync() {
    if (kIsWeb)
      announcer.update(component.snapshot, describe: component.describe);
  }

  @override
  void initState() {
    super.initState();
    sync();
  }

  @override
  void didUpdateComponent(ListResultsStatus oldComponent) {
    super.didUpdateComponent(oldComponent);
    sync();
  }

  @override
  Component build(BuildContext context) => span(
    attributes: const {
      'role': 'status',
      'aria-atomic': 'true',
      'data-slot': 'list-results-status',
      'style':
          'position:absolute;clip-path:inset(50%);width:1px;height:1px;overflow:hidden',
    },
    [.text(message)],
  );

  @override
  void dispose() {
    announcer.dispose();
    super.dispose();
  }
}
