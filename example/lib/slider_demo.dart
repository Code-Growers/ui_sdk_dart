import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class SliderDemo extends StatefulComponent {
  const SliderDemo({super.key});
  @override
  State<SliderDemo> createState() => _DemoState();
}

class _DemoState extends State<SliderDemo> {
  final slider = SliderController(initial: [20, 80], minStepsBetweenThumbs: 5);
  @override
  void initState() {
    super.initState();
    slider.addListener(refresh);
  }

  void refresh() => setState(() {});
  @override
  void dispose() {
    slider.removeListener(refresh);
    super.dispose();
  }

  @override
  Component build(BuildContext context) => div([
    p([
      .text(
        'Price range · €${slider.valueAt(0).round()} – €${slider.valueAt(1).round()}',
      ),
    ]),
    SdkSlider(
      id: 'price-range',
      controller: slider,
      name: 'price',
      thumbLabel: (i) => i == 0 ? 'Minimum price' : 'Maximum price',
      format: (v) => '€${v.round()}',
    ),
  ]);
}
