# ui_sdk_jaspr

Agent-first UI for Jaspr. Expose semantic HTML controls and use app-defined paths to reach controls inside closed views.

## Install the preview

```sh
dart pub add ui_sdk_jaspr:^0.1.0-dev.2
```

```dart
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
```

See the [quickstart](https://github.com/Code-Growers/ui_sdk_dart/blob/main/docs/get-started.md) for SDK requirements and Git setup. The [agent installation guide](https://github.com/Code-Growers/ui_sdk_dart/blob/main/docs/install-with-an-agent.md) includes a setup prompt and instructions for the bundled skill. The [runtime guide](https://github.com/Code-Growers/ui_sdk_dart/blob/main/docs/connect-an-agent.md) shows discovery, a path into a closed view, and a typed action.

The port follows Vercel UI SDK revision `3fe7192`. See the [coverage audit](https://github.com/Code-Growers/ui_sdk_dart/blob/main/COVERAGE.md) for renderer behavior and open parity work.
