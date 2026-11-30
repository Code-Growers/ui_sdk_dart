import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class CarouselDemo extends StatefulComponent {
  const CarouselDemo({super.key});
  @override
  State<CarouselDemo> createState() => _Demo();
}

class _Demo extends State<CarouselDemo> {
  final c = CarouselController(slideCount: 3, loop: true);
  @override
  Component build(BuildContext context) => SdkCarousel(
    id: 'build-stages',
    label: 'Build stages',
    controller: c,
    slideBuilder: (i) => p([
      .text(['Compile', 'Test', 'Package'][i]),
    ]),
  );
}
