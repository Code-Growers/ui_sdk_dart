import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/jaspr_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testComponents(
    'initial markup loads an invisible image and honors fallback delay',
    (tester) async {
      SdkAvatar view(Duration delay) => SdkAvatar(
        id: 'avatar',
        src: '/ada.png',
        alt: 'Ada',
        fallback: Component.text('AL'),
        delay: delay,
      );
      tester.pumpComponent(view(Duration.zero));
      expect(find.text('AL'), findsOneComponent);
      final image =
          (find.tag('img').evaluate().single as DomElement).renderObject
              as TestRenderElement;
      expect(image.attributes!['src'], '/ada.png');
      expect(image.attributes!['aria-hidden'], 'true');
      expect(image.attributes!['data-loading-status'], 'idle');
      tester.pumpComponent(view(const Duration(seconds: 1)));
      await tester.pump();
      expect(find.text('AL'), findsNothing);
    },
  );
}
