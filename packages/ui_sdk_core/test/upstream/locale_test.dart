import 'package:intl/intl.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream locale.test.ts cases. The locale tag cases
/// read the page's lang in the Jaspr renderer and are not ported here.
void main() {
  // Intl's default language comes from the machine, so a German server would
  // render markup an English page then hydrates with different text. Dart's
  // intl reads the machine's language only through findSystemLocale, which
  // sets the process default; Intl.withLocale stands in for that here.
  String numberText() {
    final number = numberInputPrimitive.create(
      const SdkNumberInputOptions.declarative(
        defaultValue: 1234.5,
        max: 5000,
        step: 0.5,
      ),
    );
    addTearDown(number.dispose);
    return number.parts.control.resolve(null).text;
  }

  String sliderText() {
    final slider = sliderPrimitive.create(
      const SdkSliderOptions.declarative(
        defaultValue: [1234.5],
        max: 5000,
        step: 0.5,
      ),
    );
    addTearDown(slider.dispose);
    return slider.api.format(slider.api.values.first);
  }

  test(
    'Slider and Number Input render the same on a German server as on an American one (number input)',
    () {
      expect(Intl.withLocale('de_DE', numberText), '1,234.5');
      expect(Intl.withLocale('en_US', numberText), '1,234.5');
    },
  );

  test(
    'Slider and Number Input render the same on a German server as on an American one (slider)',
    () {
      expect(Intl.withLocale('de_DE', sliderText), '1,234.5');
      expect(Intl.withLocale('en_US', sliderText), '1,234.5');
    },
  );
}
