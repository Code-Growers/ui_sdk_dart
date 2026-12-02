# UI SDK Dart

**Agent-first UI for Dart apps.** Give an agent a way to discover controls, follow app-defined navigation, and invoke the same actions users do.

Jaspr is the primary renderer. Flutter uses the same Dart controllers and agent API. The current previews are `0.1.0-dev.5` for Jaspr and `0.1.0-dev.4` for Flutter and Core.

## Install from pub.dev

Use the command for your renderer.

```sh
dart pub add ui_sdk_jaspr:^0.1.0-dev.5
```

Jaspr support starts with Dart 3.13 and requires Jaspr 0.24.0-beta.1 or later within the 0.24 line.

```sh
flutter pub add ui_sdk_flutter:^0.1.0-dev.4
```

The Flutter preview requires Flutter 3.50 or later. Either renderer exports the shared agent API. Use `dart pub add ui_sdk_core:^0.1.0-dev.4` if your package only needs the controllers or registry.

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
