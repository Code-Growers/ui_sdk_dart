# ui_sdk_core

Dart controllers and an app-scoped registry for agent discovery, navigation, and typed actions.

## Quickstart for agents

Paste the prompt for your renderer into your coding agent, from the root of your app. The agent installs the package and the skill, wires one workflow, and checks that an agent can find and operate it.

<!-- agent-prompt:both -->
### Jaspr

```text
Add UI SDK Dart to this Jaspr app so agents can discover and operate its controls.

1. Read https://github.com/Code-Growers/ui_sdk_dart/blob/main/llms.txt and the
   guides it links to.
2. Run `dart pub add ui_sdk_jaspr`. It needs Dart 3.13 and Jaspr 0.24.
3. If you support skills, install ui-sdk-core-agent:
   npx skills@latest add Code-Growers/ui_sdk_dart --skill ui-sdk-core-agent
4. If the project has an AGENTS.md, link the guide and llms.txt from it.
5. Wrap one existing workflow in SdkObservationScope with an
   ObservationRegistry. Check that registry.snapshot() lists its controls and
   that registry.act() runs one action along the path a user would take.
6. For a control inside a closed panel, register an AgentRevealPath and test
   that an agent can open the panel and reach the control.
```

### Flutter

```text
Add UI SDK Dart to this Flutter app so agents can discover and operate its controls.

1. Read https://github.com/Code-Growers/ui_sdk_dart/blob/main/llms.txt and the
   guides it links to.
2. Run `flutter pub add ui_sdk_flutter`. It needs Flutter 3.50.
3. If you support skills, install ui-sdk-core-agent:
   npx skills@latest add Code-Growers/ui_sdk_dart --skill ui-sdk-core-agent
4. If the project has an AGENTS.md, link the guide and llms.txt from it.
5. Wrap one existing workflow in SdkObservationScope with an
   ObservationRegistry. Check that registry.snapshot() lists its controls and
   that registry.act() runs one action along the path a user would take.
6. For a control inside a closed panel, register an AgentRevealPath and test
   that an agent can open the panel and reach the control.
```
<!-- /agent-prompt -->

## Install the preview

```sh
dart pub add ui_sdk_core:^0.1.0-dev.11
```

```dart
import 'package:ui_sdk_core/ui_sdk_core.dart';
```

See the [quickstart](https://github.com/Code-Growers/ui_sdk_dart/blob/main/docs/get-started.md) for SDK requirements and Git setup. The [agent installation guide](https://github.com/Code-Growers/ui_sdk_dart/blob/main/docs/install-with-an-agent.md) includes a setup prompt and instructions for the bundled skill. The [runtime guide](https://github.com/Code-Growers/ui_sdk_dart/blob/main/docs/connect-an-agent.md) shows discovery, a path into a closed view, and a typed action.

## Formatting numbers

`formatNumber`, `formatNumberRange`, and `formatNumberToParts` accept a locale and the same decimal, currency, percent, and measurement unit options as Slider. Parts expose their type and text for styling digits or currency symbols. Set `compactDisplay` to `NumberCompactDisplay.short` or `NumberCompactDisplay.long` for labels such as `1.2M` or `1.2 million`.

```dart
const speed = NumberInputFormat(style: NumberInputStyle.unit, unit: 'kilometer-per-hour');
final speedLabel = formatNumber(88, locale: 'en-US', options: speed); // 88 km/h
const percent = NumberInputFormat(style: NumberInputStyle.percent);
final label = formatNumber(0.125, locale: 'de', options: percent, step: 0.001);
final range = formatNumberRange(0.05, 0.10, locale: 'de', options: percent);
final parts = formatNumberToParts(0.125, locale: 'de', options: percent, step: 0.001);
```

Browsers use their built-in range formatter when available. The Dart VM uses CLDR range separators, approximation signs, and plural forms. Both platforms preserve both signs when the endpoints are negative.

The port follows Vercel UI SDK revision `cb749d2`. See the [coverage audit](https://github.com/Code-Growers/ui_sdk_dart/blob/main/COVERAGE.md) for renderer behavior and open parity work.
