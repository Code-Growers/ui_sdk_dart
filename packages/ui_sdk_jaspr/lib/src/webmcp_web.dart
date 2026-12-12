import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

extension type _ModelContext._(JSObject _) implements JSObject {
  external JSPromise<JSAny?> registerTool(JSObject tool, JSObject options);
}

extension type _ToolContext._(JSObject _) implements JSObject {
  external web.AbortSignal? get signal;
}

_ModelContext? _findModelContext() {
  final doc = web.document as JSObject;
  if (doc.has('modelContext')) {
    final value = doc['modelContext'];
    if (value != null && value.isA<JSObject>()) {
      return value as _ModelContext;
    }
  }
  final nav = web.window.navigator as JSObject;
  if (nav.has('modelContext')) {
    final value = nav['modelContext'];
    if (value != null && value.isA<JSObject>()) {
      return value as _ModelContext;
    }
  }
  return null;
}

/// Registers [registry]'s `act`, `query`, and `snapshot` tools with the
/// browser's WebMCP (`document.modelContext` / `navigator.modelContext`) when
/// available, and returns a disposer that unregisters them.
///
/// Because a browser agent is external to the application, [allow] is required
/// to approve each step (including steps marked with `confirm`).
void Function() registerTools(
  ObservationRegistry registry, {
  required AgentAllow allow,
}) {
  final context = _findModelContext();
  if (context == null) return () {};
  final dispatcher = AgentToolDispatcher(registry, allow: allow);
  final controller = web.AbortController();
  final options = JSObject()..['signal'] = controller.signal;

  for (final tool in dispatcher.tools) {
    final descriptor = tool.toJson().jsify()! as JSObject;
    descriptor['execute'] = ((JSAny? rawInput, [JSAny? rawContext]) {
      final input = _decodeInput(rawInput);
      final cancel = _abortFuture(rawContext);
      return _execute(dispatcher, tool.name, input, cancel).toJS;
    }).toJS;

    final promise = context.registerTool(descriptor, options);
    unawaited(
      promise.toDart.catchError((Object error) {
        final name = _errorName(error);
        if (SdkDevtools.enabled &&
            name != 'NotAllowedError' &&
            name != 'AbortError') {
          SdkDevtools.warn(
            'registerTools could not register ${tool.name}: $error',
            component: 'registerTools',
          );
        }
        return null;
      }),
    );
  }
  return () => controller.abort();
}

Future<JSAny?> _execute(
  AgentToolDispatcher dispatcher,
  String name,
  Map<String, Object?> input,
  Future<void>? cancel,
) async {
  final result = await dispatcher.call(name, input, null, cancel);
  return result.jsify();
}

Map<String, Object?> _decodeInput(JSAny? raw) {
  final dart = raw?.dartify();
  if (dart is Map) {
    return {for (final entry in dart.entries) '${entry.key}': entry.value};
  }
  return const {};
}

Future<void>? _abortFuture(JSAny? rawContext) {
  if (rawContext == null || !rawContext.isA<JSObject>()) return null;
  final ctx = rawContext as _ToolContext;
  final signal = ctx.signal;
  if (signal == null) return null;
  if (signal.aborted) return Future<void>.value();
  final completer = Completer<void>();
  late final JSFunction onAbort;
  onAbort = (() {
    if (!completer.isCompleted) completer.complete();
    signal.removeEventListener('abort', onAbort);
  }).toJS;
  signal.addEventListener('abort', onAbort);
  return completer.future;
}

String? _errorName(Object error) {
  if (error is JSObject && error.has('name')) {
    final value = error['name']?.dartify();
    if (value is String) return value;
  }
  return null;
}
