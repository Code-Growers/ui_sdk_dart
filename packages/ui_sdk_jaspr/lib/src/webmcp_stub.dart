import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Registers [registry]'s `act`, `query`, and `snapshot` tools with the
/// browser's WebMCP (`document.modelContext` / `navigator.modelContext`) when
/// available, and returns a disposer that unregisters them. On the server this
/// is a no-op.
void Function() registerTools(
  ObservationRegistry registry, {
  required AgentAllow allow,
  AgentToolError? onError,
}) => () {};
