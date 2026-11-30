import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class WaterfallDemo extends StatefulComponent {
  const WaterfallDemo({super.key});
  @override
  State<WaterfallDemo> createState() => _Demo();
}

class _Demo extends State<WaterfallDemo> {
  final trace = WaterfallController(
    [
      WaterfallSpan(
        'build',
        'Build',
        0,
        900,
        children: [
          WaterfallSpan('compile', 'Compile', 50, 600),
          WaterfallSpan('link', 'Link', 690, 170),
        ],
      ),
      WaterfallSpan('test', 'Test', 920, 380),
    ],
    expanded: ['build'],
  );
  @override
  Component build(BuildContext context) => SdkWaterfall(
    id: 'build-trace',
    label: 'Build trace',
    controller: trace,
    viewportExtent: 128,
    marks: {650: 'Bundle ready'},
    columns: [
      WaterfallColumn(
        'duration',
        'Duration',
        (s) => trace.timeLabel(s.duration),
      ),
    ],
  );
}
