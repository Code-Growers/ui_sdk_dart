import 'dart:io';

import 'package:markdown/markdown.dart';

void main() {
  final output = Directory('../build/docs')..createSync(recursive: true);
  const pages = {
    'get-started': ('Get started', 'index.html'),
    'install-with-an-agent': (
      'Install with an agent',
      'install-with-an-agent.html',
    ),
    'connect-an-agent': ('Connect an agent', 'connect-an-agent.html'),
    'renderer-differences': (
      'Renderer differences',
      'renderer-differences.html',
    ),
  };
  for (final (source, (title, file)) in pages.entries.map(
    (page) => (page.key, page.value),
  )) {
    var guide = File('../docs/$source.md').readAsStringSync();
    for (final entry in pages.entries) {
      guide = guide.replaceAll('](${entry.key}.md)', '](${entry.value.$2})');
    }
    var html = markdownToHtml(guide, extensionSet: ExtensionSet.gitHubFlavored);
    if (source == 'install-with-an-agent') {
      html = html.replaceFirst('<pre>', '''
<button type="button" id="copy-prompt" hidden>Copy agent setup prompt</button>
<span id="copy-status" role="status"></span>
<pre id="setup-prompt">''');
      html += '''
<script>
const button = document.getElementById('copy-prompt');
button.hidden = !navigator.clipboard;
button.addEventListener('click', async () => {
  const status = document.getElementById('copy-status');
  try {
    const prompt = document.getElementById('setup-prompt').textContent;
    await navigator.clipboard.writeText(prompt.trim());
    status.textContent = 'Prompt copied.';
  } catch {
    status.textContent = 'Select the prompt and copy it manually.';
  }
});
</script>''';
    }
    final links = [
      for (final (name, target) in pages.values) '<a href="$target">$name</a>',
      '<a href="demo/">Jaspr demo</a>',
      '<a href="api/core/">Core API</a>',
      '<a href="api/jaspr/">Jaspr API</a>',
      '<a href="api/flutter/">Flutter API</a>',
      '<a href="llms.txt">llms.txt</a>',
    ].join('\n');
    File('${output.path}/$file').writeAsStringSync('''
<!doctype html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>$title · UI SDK Dart</title>
<style>
  body { margin: 3rem auto; padding: 0 1.25rem; max-width: 72ch; font: 1rem/1.6 system-ui; }
  nav { display: flex; flex-wrap: wrap; gap: .5rem 1rem; margin-bottom: 2rem; }
  pre { overflow-x: auto; padding: 1rem; background: #f1f5f4; }
  th, td { text-align: start; padding: .25rem .75rem; }
</style>
<nav aria-label="Documentation">$links</nav>
<main>$html</main>
</html>
''');
  }
  File('../llms.txt').copySync('${output.path}/llms.txt');
  final demo = Directory('build/jaspr');
  for (final file in demo.listSync(recursive: true).whereType<File>()) {
    final relative = file.path.substring(demo.path.length + 1);
    final target = File('${output.path}/demo/$relative')
      ..parent.createSync(recursive: true);
    if (relative == 'index.html') {
      target.writeAsStringSync(
        file.readAsStringSync().replaceFirst(
          '<base href="/"/>',
          '<base href="./"/>',
        ),
      );
    } else {
      file.copySync(target.path);
    }
  }
}
