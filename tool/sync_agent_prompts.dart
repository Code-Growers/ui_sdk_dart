// Copies the agent setup prompts in docs/agent-prompts into every README and
// guide that marks a place for them, so each copy stays the same.
//
// Run from the repository root: `dart run tool/sync_agent_prompts.dart`.
// Pass `--check` to fail instead of writing when a copy is out of date.
import 'dart:io';

const files = [
  'README.md',
  'docs/get-started.md',
  'docs/install-with-an-agent.md',
  'packages/ui_sdk_core/README.md',
  'packages/ui_sdk_jaspr/README.md',
  'packages/ui_sdk_flutter/README.md',
];

final _region = RegExp(
  r'<!-- agent-prompt:(jaspr|flutter|both) -->\n.*?<!-- /agent-prompt -->',
  dotAll: true,
);

String _block(String renderer) {
  final prompt = File('docs/agent-prompts/$renderer.txt')
      .readAsStringSync()
      .trim();
  return '```text\n$prompt\n```';
}

String render(String kind) => switch (kind) {
  'both' =>
    '### Jaspr\n\n${_block('jaspr')}\n\n### Flutter\n\n${_block('flutter')}',
  _ => _block(kind),
};

void main(List<String> args) {
  final check = args.contains('--check');
  final stale = <String>[];
  for (final path in files) {
    final file = File(path);
    final text = file.readAsStringSync();
    if (!_region.hasMatch(text)) {
      stderr.writeln('$path has no agent-prompt marker');
      exitCode = 1;
      continue;
    }
    final updated = text.replaceAllMapped(
      _region,
      (match) =>
          '<!-- agent-prompt:${match[1]} -->\n${render(match[1]!)}\n'
          '<!-- /agent-prompt -->',
    );
    if (updated == text) continue;
    stale.add(path);
    if (!check) file.writeAsStringSync(updated);
  }
  if (check && stale.isNotEmpty) {
    stderr.writeln('Out of date: ${stale.join(', ')}');
    exitCode = 1;
  } else if (stale.isNotEmpty) {
    print('Updated ${stale.join(', ')}');
  }
}
