import 'dart:convert';
import 'dart:developer' as developer;

import 'package:ui_sdk_core/ui_sdk_core.dart';

/// The Dart VM Service extension name that returns the JSON Schema tool list.
const String uiSdkToolsExtension = 'ext.ui_sdk.tools';

/// The Dart VM Service extension name that invokes `act`, `query`, or
/// `snapshot` on the active [ObservationRegistry].
const String uiSdkCallExtension = 'ext.ui_sdk.call';

AgentToolDispatcher? _activeDispatcher;
bool _extensionsRegistered = false;

/// Exposes [registry]'s `act`, `query`, and `snapshot` tools over the Dart VM
/// Service (`ext.ui_sdk.tools` and `ext.ui_sdk.call`) so external agents and
/// the `ui_sdk_mcp` bridge can inspect and operate a running Flutter app
/// without opening extra network ports.
///
/// Returns a disposer that disconnects this registration. For in-app LLM
/// function calling, use [AgentToolDispatcher] directly.
void Function() registerFlutterAgentTools(
  ObservationRegistry registry, {
  AgentAllow? allow,
}) {
  final dispatcher = AgentToolDispatcher(registry, allow: allow);
  _activeDispatcher = dispatcher;
  if (!_extensionsRegistered) {
    _extensionsRegistered = true;
    developer.registerExtension(uiSdkToolsExtension, (_, _) async {
      final tools = agentTools.map((tool) => tool.toJson()).toList();
      return developer.ServiceExtensionResponse.result(
        jsonEncode({'tools': tools}),
      );
    });
    developer.registerExtension(uiSdkCallExtension, (_, parameters) async {
      final current = _activeDispatcher;
      if (current == null) {
        return developer.ServiceExtensionResponse.result(
          jsonEncode({'error': 'No ObservationRegistry is currently active.'}),
        );
      }
      final name = parameters['name'] ?? '';
      Map<String, Object?> input = const {};
      final rawArgs = parameters['arguments'];
      if (rawArgs != null && rawArgs.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawArgs);
          if (decoded is Map) {
            input = {
              for (final entry in decoded.entries) '${entry.key}': entry.value,
            };
          } else {
            return developer.ServiceExtensionResponse.result(
              jsonEncode({'error': 'arguments must be a JSON object.'}),
            );
          }
        } on FormatException catch (error) {
          return developer.ServiceExtensionResponse.result(
            jsonEncode({'error': 'Invalid JSON arguments: ${error.message}'}),
          );
        }
      }
      final result = await current.call(name, input);
      return developer.ServiceExtensionResponse.result(
        jsonEncode({'result': result}),
      );
    });
  }
  return () {
    if (identical(_activeDispatcher, dispatcher)) {
      _activeDispatcher = null;
    }
  };
}
