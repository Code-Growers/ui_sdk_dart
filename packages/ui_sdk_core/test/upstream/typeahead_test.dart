import 'package:test/test.dart';
import 'package:ui_sdk_core/src/typeahead.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream typeahead.test.ts cases.
void main() {
  const now = Duration(seconds: 1);

  int search(Typeahead typeahead, String key, List<String> labels, int index) {
    final found = typeahead.search<int>(
      key,
      [for (var i = 0; i < labels.length; i++) i],
      index,
      (i) => labels[i],
      now,
    );
    return found ?? -1;
  }

  String? type(List<String> labels, String keys, [int current = -1]) {
    final typeahead = Typeahead();
    var index = current;
    for (final key in keys.split('')) {
      final found = search(typeahead, key, labels, index);
      if (found != -1) index = found;
    }
    return index < 0 ? null : labels[index];
  }

  group('typeahead', () {
    test('matches ignoring case and accents', () {
      expect(foldText('Éditer'), 'editer');
      expect(type(['Fichier', 'Éditer'], 'e'), 'Éditer');
    });

    test('matches non-Latin scripts', () {
      expect(type(['Файл', 'Журнал'], 'ж'), 'Журнал');
    });

    test('a repeated letter cycles through matches', () {
      expect(type(['Lamp', 'Lock', 'Note'], 'll'), 'Lock');
    });

    test('a label that starts with the doubled letter still wins', () {
      expect(type(['Lamp', 'llama', 'Lock'], 'll'), 'llama');
    });

    test('a single letter starts after the current item', () {
      expect(type(['Date', 'Delete'], 'd', 0), 'Delete');
    });

    test('a longer prefix can stay on the current item', () {
      expect(type(['Share', 'Show sidebar'], 'sha', 0), 'Share');
    });

    test('with nothing highlighted, a longer query starts from the first item, '
        'not the last', () {
      final typeahead = Typeahead();
      const labels = ['Bar', 'Car', 'Bat'];
      expect(search(typeahead, 'b', labels, -1), 0);
      expect(search(typeahead, 'a', labels, -1), 0);
    });

    test('a third press of the same letter keeps stepping', () {
      expect(type(['Lamp', 'Lock', 'Loop', 'Note'], 'lll'), 'Loop');
    });

    test('space only continues a search', () {
      expect(search(Typeahead(), ' ', ['Open file'], -1), -1);
    });
  });
}
