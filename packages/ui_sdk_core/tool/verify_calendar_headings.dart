import 'dart:convert';
import 'dart:io';

import 'package:ui_sdk_core/ui_sdk_core.dart';

const revision = 'aba5a0ef85cc9eab6c55b237b4012e36c406a380';

Future<String> run(String executable, List<String> arguments) async {
  final result = await Process.run(executable, arguments);
  if (result.exitCode != 0) {
    throw ProcessException(
      executable,
      arguments,
      result.stderr.toString(),
      result.exitCode,
    );
  }
  return result.stdout as String;
}

Future<void> main(List<String> arguments) async {
  if (arguments.length != 3) {
    stderr.writeln(
      'Usage: dart run tool/verify_calendar_headings.dart <upstream repo> <cldr-core 48.1.0 directory> <Firefox 145 js shell>',
    );
    exitCode = 64;
    return;
  }
  final [repo, cldr, shell] = arguments;
  final directory = await Directory.systemTemp.createTemp('calendar-headings-');
  File local(String name) => File.fromUri(directory.uri.resolve(name));
  try {
    for (final name in ['format.ts', 'plain-date.ts']) {
      final source = await run('git', [
        '-C',
        repo,
        'show',
        '$revision:packages/core/src/foundation/date/$name',
      ]);
      await local(name).writeAsString(source);
    }
    await File.fromUri(
      Platform.script.resolve('calendar_heading_samples.js'),
    ).copy(local('samples.js').path);
    final bundle = local('bundle.js').path;
    await run('bun', [
      'build',
      local('samples.js').path,
      '--target=browser',
      '--format=iife',
      '--outfile',
      bundle,
    ]);
    final oracle = await Process.start(shell, [bundle, cldr]);
    final errors = stderr.addStream(oracle.stderr);
    var comparisons = 0, differences = 0;
    try {
      await for (final line
          in oracle.stdout
              .transform(utf8.decoder)
              .transform(const LineSplitter())) {
        final [String locale, String width, List cases] =
            jsonDecode(line) as List;
        final format = DateTextFormat(locale);
        final length = CalendarNameFormat.values.byName(width);
        for (final sample in cases.cast<List>()) {
          final [String from, String? to, String expected] = sample;
          final start = DateTime.parse(from);
          final actual = to == null
              ? format.formatMonth(start, length)
              : format.formatMonthRange(start, DateTime.parse(to), length);
          comparisons++;
          if (actual == expected) continue;
          if (++differences <= 20) {
            stdout.writeln(
              '$locale $width $from ${to ?? ""}: expected "$expected", got "$actual"',
            );
          }
        }
      }
    } catch (_) {
      oracle.kill();
      rethrow;
    } finally {
      await errors;
    }
    final status = await oracle.exitCode;
    if (status != 0) {
      throw StateError('Reference formatter exited with $status.');
    }
    stdout.writeln(
      '$comparisons calendar headings compared, $differences differences.',
    );
    // Detect an incompatible locale inventory or incomplete reference stream.
    if (comparisons != 471600 || differences != 0) exitCode = 1;
  } finally {
    await directory.delete(recursive: true);
  }
}
