// Assembles the documentation site in ../build/docs: the Jaspr docs site from
// ../site at the root, this demo under demo/, and llms.txt. The API references
// are added by the Pages workflow. Run after `jaspr build` here and in ../site.
import 'dart:io';

const _site = '../site/build/jaspr';

/// The guide pages the old site served as single HTML files.
const _moved = {
  'index.html': './',
  'install-with-an-agent.html': 'install-with-an-agent/',
  'connect-an-agent.html': 'connect-an-agent/',
  'renderer-differences.html': 'renderer-differences/',
};

void main() {
  final output = Directory('../build/docs')..createSync(recursive: true);
  _copy(Directory(_site), output.path);
  for (final MapEntry(key: file, value: target) in _moved.entries) {
    // index.html is the new site's own home page.
    if (file == 'index.html') continue;
    File('${output.path}/$file').writeAsStringSync('''
<!doctype html>
<meta charset="utf-8">
<title>Moved</title>
<meta http-equiv="refresh" content="0; url=$target">
<link rel="canonical" href="$target">
<a href="$target">This page moved.</a>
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

/// Copies the built site, leaving out build_runner's package sources.
void _copy(Directory from, String to) {
  for (final entity in from.listSync(recursive: true)) {
    if (entity is! File) continue;
    final relative = entity.path.substring(from.path.length + 1);
    if (relative.startsWith('packages/') || relative.startsWith('.')) continue;
    entity.copySync(
      (File('$to/$relative')..parent.createSync(recursive: true)).path,
    );
  }
}
