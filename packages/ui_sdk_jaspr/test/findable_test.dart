import 'package:test/test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  test('hidden attributes preserve the searchable value in HTML', () {
    expect(hiddenAttrs(true, true), isEmpty);
    expect(hiddenAttrs(true, false), isEmpty);
    expect(hiddenAttrs(false, true), {'hidden': 'until-found'});
    expect(hiddenAttrs(false, false), {'hidden': ''});
  });

  test('server rendering can query page search support', () {
    expect(supportsHiddenUntilFound(), isFalse);
  }, testOn: 'vm');

  test(
    'a custom panel follows owner changes and detaches its search binding',
    () async {
      expect(supportsHiddenUntilFound(), isTrue);
      final panel = web.HTMLDivElement();
      final events = <web.Event>[];
      var shown = false, searchable = true;
      final binding = bindFindable(
        panel,
        shown: () => shown,
        findable: () => searchable,
        reveal: events.add,
      );
      addTearDown(binding.call);
      expect(panel.getAttribute('hidden'), 'until-found');

      final match = web.Event('beforematch');
      panel.dispatchEvent(match);
      expect(events, [match]);
      panel.removeAttribute('hidden');
      await Future<void>.delayed(Duration.zero);
      expect(panel.getAttribute('hidden'), 'until-found');

      shown = true;
      panel.removeAttribute('hidden');
      await Future<void>.delayed(Duration.zero);
      expect(panel.hasAttribute('hidden'), isFalse);
      shown = false;
      binding.check();
      expect(panel.getAttribute('hidden'), 'until-found');
      searchable = false;
      binding.check();
      expect(panel.getAttribute('hidden'), '');

      binding();
      searchable = true;
      panel.removeAttribute('hidden');
      panel.dispatchEvent(web.Event('beforematch'));
      await Future<void>.delayed(Duration.zero);
      expect(panel.hasAttribute('hidden'), isFalse);
      expect(events, [match]);
    },
    testOn: 'browser',
  );
}
