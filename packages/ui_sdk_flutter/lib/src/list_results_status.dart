import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Announces how many results a filtered list shows.
class ListResultsStatus extends StatefulWidget {
  const ListResultsStatus(
    this.snapshot, {
    this.describe,
    this.hasEmptyPart = false,
  });

  final ListResultsAnnouncement? snapshot;
  final bool hasEmptyPart;
  final String? Function(ListResultsAnnouncement)? describe;

  @override
  State<ListResultsStatus> createState() => _ListResultsStatusState();
}

class _ListResultsStatusState extends State<ListResultsStatus> {
  late final announcer = ListResultsAnnouncer((text) {
    if (mounted) setState(() => message = text);
  });
  String message = '';

  void sync() => announcer.update(
    widget.snapshot,
    describe: widget.describe,
    hasEmptyPart: widget.hasEmptyPart,
  );

  @override
  void initState() {
    super.initState();
    sync();
  }

  @override
  void didUpdateWidget(ListResultsStatus oldWidget) {
    super.didUpdateWidget(oldWidget);
    sync();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    label: message,
    child: const SizedBox(width: 1, height: 1),
  );

  @override
  void dispose() {
    announcer.dispose();
    super.dispose();
  }
}
