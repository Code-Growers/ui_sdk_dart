import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Stdio Model Context Protocol (MCP) server bridging external MCP clients
/// (OpenCode, Claude Code, Cursor, etc.) to a running Flutter or Dart app that
/// called `registerFlutterAgentTools(registry)`.
///
/// Usage:
///   UI_SDK_VM_SERVICE_URI=http://127.0.0.1:54321/token=/ \
///     dart run ui_sdk_core:ui_sdk_mcp
///
/// The URI holds a token that gives access to the app. `--uri <uri>` works too,
/// but other users of the machine may see a command's arguments.
Future<void> main(List<String> args) async {
  final uri = _parseUri(args);
  if (uri == null) {
    stderr.writeln(
      'Set the UI_SDK_VM_SERVICE_URI environment variable to the VM Service '
      'URI and run: dart run ui_sdk_core:ui_sdk_mcp\n'
      'Or pass --uri <vm-service-uri>. The URI holds an access token, and '
      'other users of this machine may see it in the arguments.',
    );
    exitCode = 64;
    return;
  }

  final client = _VmServiceClient(_toWebSocketUri(uri));
  final server = _McpStdioServer(client);
  await server.run();
  await client.close();
}

String? _parseUri(List<String> args) {
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg == '--uri' && i + 1 < args.length) return args[i + 1];
    if (arg.startsWith('--uri=')) return arg.substring('--uri='.length);
  }
  final env = Platform.environment['UI_SDK_VM_SERVICE_URI'];
  return env != null && env.isNotEmpty ? env : null;
}

Uri _toWebSocketUri(String raw) {
  final parsed = Uri.parse(raw.trim());
  final scheme = switch (parsed.scheme) {
    'http' => 'ws',
    'https' => 'wss',
    final other => other,
  };
  var path = parsed.path;
  if (!path.endsWith('/ws')) {
    path = path.endsWith('/') ? '${path}ws' : '$path/ws';
  }
  return parsed.replace(scheme: scheme, path: path);
}

class _VmServiceClient {
  _VmServiceClient(this.uri);
  final Uri uri;
  WebSocket? _socket;
  int _nextId = 1;
  final _pending = <int, Completer<Map<String, Object?>>>{};
  String? _isolateId;

  Future<void> _ensureConnected() async {
    if (_socket != null && _socket!.readyState == WebSocket.open) return;
    _socket = await WebSocket.connect(uri.toString());
    _socket!.listen(
      (raw) {
        if (raw is! String) return;
        final message = jsonDecode(raw);
        if (message is! Map<String, Object?>) return;
        final id = message['id'];
        if (id is int) {
          final completer = _pending.remove(id);
          if (completer == null) return;
          if (message.containsKey('error')) {
            completer.completeError(
              StateError('VM Service error: ${message['error']}'),
            );
          } else {
            final result = message['result'];
            completer.complete(
              result is Map<String, Object?> ? result : <String, Object?>{},
            );
          }
        }
      },
      onDone: _failPending,
      onError: (_) => _failPending(),
    );
  }

  void _failPending() {
    _socket = null;
    _isolateId = null;
    final pending = _pending.values.toList();
    _pending.clear();
    for (final completer in pending) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('VM Service connection closed.'));
      }
    }
  }

  Future<Map<String, Object?>> _rpc(
    String method, [
    Map<String, Object?> params = const {},
  ]) async {
    await _ensureConnected();
    final id = _nextId++;
    final completer = Completer<Map<String, Object?>>();
    _pending[id] = completer;
    _socket!.add(
      jsonEncode({
        'jsonrpc': '2.0',
        'id': id,
        'method': method,
        'params': params,
      }),
    );
    return completer.future;
  }

  Future<String> _resolveIsolate() async {
    if (_isolateId case final id?) return id;
    final vm = await _rpc('getVM');
    final isolates = vm['isolates'];
    if (isolates is List && isolates.isNotEmpty) {
      for (final isolate in isolates) {
        if (isolate is Map && isolate['id'] is String) {
          final id = isolate['id']! as String;
          // Prefer an isolate that has registered ext.ui_sdk.call.
          final info = await _rpc('getIsolate', {'isolateId': id});
          final exts = info['extensionRPCs'];
          if (exts is List && exts.contains('ext.ui_sdk.call')) {
            return _isolateId = id;
          }
        }
      }
      final first = isolates.first;
      if (first is Map && first['id'] is String) {
        return _isolateId = first['id']! as String;
      }
    }
    throw StateError('No active Dart isolate found at $uri.');
  }

  Future<Object?> callTool(String name, Map<String, Object?> arguments) async {
    final isolateId = await _resolveIsolate();
    try {
      final response = await _rpc('ext.ui_sdk.call', {
        'isolateId': isolateId,
        'name': name,
        'arguments': jsonEncode(arguments),
      });
      if (response.containsKey('error')) return response;
      return response['result'];
    } catch (_) {
      // Retry once after clearing cached isolate (e.g. after hot restart).
      _isolateId = null;
      final freshId = await _resolveIsolate();
      final response = await _rpc('ext.ui_sdk.call', {
        'isolateId': freshId,
        'name': name,
        'arguments': jsonEncode(arguments),
      });
      if (response.containsKey('error')) return response;
      return response['result'];
    }
  }

  Future<void> close() async {
    await _socket?.close();
    _failPending();
  }
}

class _McpStdioServer {
  _McpStdioServer(this.vm);
  final _VmServiceClient vm;

  Future<void> run() async {
    final lines = stdin.transform(utf8.decoder).transform(const LineSplitter());
    await for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      Object? decoded;
      try {
        decoded = jsonDecode(trimmed);
      } on FormatException catch (error) {
        _sendError(null, -32700, 'Parse error: ${error.message}');
        continue;
      }
      if (decoded is! Map<String, Object?>) {
        _sendError(null, -32600, 'Invalid JSON-RPC request.');
        continue;
      }
      await _handle(decoded);
    }
  }

  Future<void> _handle(Map<String, Object?> request) async {
    final id = request['id'];
    final method = request['method'];
    final params = request['params'];
    if (method is! String) {
      if (id != null) _sendError(id, -32600, 'Missing method.');
      return;
    }
    // Notifications have no id and expect no response.
    if (id == null) return;

    switch (method) {
      case 'initialize':
        _sendResult(id, {
          'protocolVersion': '2024-11-05',
          'capabilities': {'tools': <String, Object?>{}},
          'serverInfo': {'name': 'ui_sdk_mcp', 'version': '0.1.0'},
        });
      case 'ping':
        _sendResult(id, <String, Object?>{});
      case 'tools/list':
        _sendResult(id, {
          'tools': agentTools.map((tool) => tool.toJson()).toList(),
        });
      case 'tools/call':
        if (params is! Map<String, Object?> || params['name'] is! String) {
          _sendError(id, -32602, 'tools/call requires a string "name".');
          return;
        }
        final name = params['name']! as String;
        final rawArgs = params['arguments'];
        final args = rawArgs is Map
            ? {for (final entry in rawArgs.entries) '${entry.key}': entry.value}
            : const <String, Object?>{};
        try {
          final result = await vm.callTool(name, args);
          final isError =
              result is Map &&
              (result['ok'] == false || result.containsKey('error'));
          _sendResult(id, {
            'content': [
              {'type': 'text', 'text': jsonEncode(result)},
            ],
            'isError': isError,
          });
        } catch (error) {
          _sendResult(id, {
            'content': [
              {
                'type': 'text',
                'text': jsonEncode({'error': error.toString()}),
              },
            ],
            'isError': true,
          });
        }
      default:
        _sendError(id, -32601, 'Method not found: $method');
    }
  }

  void _sendResult(Object id, Object? result) {
    stdout.writeln(jsonEncode({'jsonrpc': '2.0', 'id': id, 'result': result}));
  }

  void _sendError(Object? id, int code, String message) {
    stdout.writeln(
      jsonEncode({
        'jsonrpc': '2.0',
        'id': id,
        'error': {'code': code, 'message': message},
      }),
    );
  }
}
