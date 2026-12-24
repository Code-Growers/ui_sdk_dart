# UI SDK Dart

**Agent-first UI for Dart apps.** Give an agent a way to discover controls, follow app-defined navigation, and invoke the same actions users do.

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

## Install from pub.dev

Jaspr is the primary renderer. Flutter uses the same Dart controllers and agent API. The current preview is `0.1.0-dev.15` for Jaspr, `0.1.0-dev.13` for Flutter and `0.1.0-dev.14` for the core.

Use the command for your renderer.

```sh
dart pub add ui_sdk_jaspr:^0.1.0-dev.12
```

Jaspr support starts with Dart 3.13 and requires Jaspr 0.24.0-beta.3 or later within the 0.24 line.

```sh
flutter pub add ui_sdk_flutter:^0.1.0-dev.12
```

The Flutter preview requires Flutter 3.50 or later. Either renderer exports the shared agent API. Use `dart pub add ui_sdk_core:^0.1.0-dev.12` if your package only needs the controllers or registry.

## Start from Git

To work from source, clone [the repository](https://github.com/Code-Growers/ui_sdk_dart). Use `path:` dependencies for the renderer and override `ui_sdk_core` in the consuming app's `pubspec_overrides.yaml` to point to that checkout. The repository examples already have these local overrides.

For a checkout next to your app, add the renderer to your app's `pubspec.yaml`.

```yaml
dependencies:
  ui_sdk_jaspr:
    path: ../ui_sdk_dart/packages/ui_sdk_jaspr
```

Use `ui_sdk_flutter` and its package path for Flutter. In either app, add the core override to `pubspec_overrides.yaml`.

```yaml
dependency_overrides:
  ui_sdk_core:
    path: ../ui_sdk_dart/packages/ui_sdk_core
```

Run `dart pub get` from `example/` and `jaspr build` to build the Jaspr demo. From `example_flutter/`, run `flutter pub get` and `flutter run -d chrome` to open the Flutter demo.

## Guides

- [Install with a coding agent](install-with-an-agent.md)
- [Connect an agent to a running app](connect-an-agent.md)
- [Component coverage and compatibility](https://github.com/Code-Growers/ui_sdk_dart/blob/main/COVERAGE.md)
