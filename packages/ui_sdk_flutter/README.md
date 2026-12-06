# ui_sdk_flutter

Agent-first UI for Flutter. Expose widget state and actions through the same agent API as Jaspr.

## Quickstart for agents

Paste this prompt into your coding agent, from the root of your app. The agent installs the package and the skill, wires one workflow, and checks that an agent can find and operate it.

<!-- agent-prompt:flutter -->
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
flutter pub add ui_sdk_flutter:^0.1.0-dev.6
```

```dart
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';
```

See the [quickstart](https://github.com/Code-Growers/ui_sdk_dart/blob/main/docs/get-started.md) for SDK requirements and Git setup. The [agent installation guide](https://github.com/Code-Growers/ui_sdk_dart/blob/main/docs/install-with-an-agent.md) includes a setup prompt and instructions for the bundled skill. The [runtime guide](https://github.com/Code-Growers/ui_sdk_dart/blob/main/docs/connect-an-agent.md) shows discovery, a path into a closed view, and a typed action.

The port follows Vercel UI SDK revision `5afb362`. See the [coverage audit](https://github.com/Code-Growers/ui_sdk_dart/blob/main/COVERAGE.md) for renderer behavior and open parity work.
