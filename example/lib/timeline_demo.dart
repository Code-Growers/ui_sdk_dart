import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class TimelineDemo extends StatefulComponent {
  const TimelineDemo({super.key});
  @override
  State<TimelineDemo> createState() => _TimelineDemoState();
}

class _TimelineDemoState extends State<TimelineDemo> {
  final timeline = TimelineController(const [
    TimelineItem('draft', 'Draft prepared', status: TimelineStatus.complete),
    TimelineItem(
      'review',
      'Peer review',
      status: TimelineStatus.current,
      description: 'Two reviewers assigned.',
    ),
    TimelineItem('release', 'Release', status: TimelineStatus.upcoming),
  ], feed: true);
  @override
  Component build(BuildContext context) => SdkTimeline(
    controller: timeline,
    id: 'release-timeline',
    label: 'Release history',
  );
}
