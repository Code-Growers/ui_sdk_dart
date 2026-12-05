@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'segmented indicators measure in local layout coordinates inside a rotated and scrolled container',
    (tester) async {
      final segments = RadioController(['one', 'two', 'three'], initial: 'one');
      tester.pumpComponent(
        div(
          attributes: {
            'style':
                'transform:rotate(35deg) scale(.8);transform-origin:top left',
          },
          [
            Component.element(
              tag: 'style',
              children: [
                Component.text(
                  '#geometry{position:relative;display:flex;width:110px;overflow:auto;border:3px solid transparent}'
                  '#geometry label{display:block;flex:0 0 64.5px;height:26.5px}'
                  '#geometry-indicator{position:absolute}',
                ),
              ],
            ),
            SdkSegmentedControl(
              id: 'geometry',
              label: 'Range',
              controller: segments,
              itemBuilder: (v, _) => .text(v),
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final list = web.document.getElementById('geometry') as web.HTMLElement;
      final indicator =
          web.document.getElementById('geometry-indicator') as web.HTMLElement;
      double coordinate(String name) => double.parse(
        indicator.style
            .getPropertyValue('--segmented-control-indicator-$name')
            .replaceAll('px', ''),
      );
      list.scrollLeft = 35;
      segments.setValue('three');
      await pumpEventQueue();
      expect(coordinate('left'), closeTo(129, .51));
      expect(coordinate('top'), closeTo(0, .51));
      expect(coordinate('width'), closeTo(64.5, .1));
      expect(coordinate('height'), closeTo(26.5, .1));
      expect(coordinate('right'), closeTo(0, 1));
    },
  );

  testClient('agent rating writes validate and submit the selected score', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final rating = RatingController(step: 1 / 3);
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: form(id: 'rating-form', [
          SdkRating.stars(
            id: 'stars',
            label: 'Score',
            controller: rating,
            name: 'score',
            starBuilder: (_) => .text('★'),
          ),
        ]),
      ),
    );
    await pumpEventQueue();
    Future<AgentStatus> setScore(Object? value) async => (await registry.act([
      AgentStep('Score', 'setValue', [value]),
    ])).status;
    // The score is kept to four places, as upstream's, so 2/3 is refused as
    // a number the rating moved, and the score it holds is written as is.
    expect(await setScore(2 / 3), AgentStatus.refused);
    expect(await setScore(.6667), AgentStatus.completed);
    expect(await setScore(.6667), AgentStatus.completed);
    // A value off the scale is refused; one that isn't a number at all is
    // not of the option's kind. Text with a number in it is read as the
    // number, as upstream does.
    expect(await setScore(0.5), AgentStatus.refused);
    for (final invalid in [
      true,
      [1],
      'two',
    ]) {
      expect(await setScore(invalid), AgentStatus.invalidArgument);
    }
    await pumpEventQueue();
    final owner =
        web.document.getElementById('rating-form') as web.HTMLFormElement;
    expect((web.FormData(owner).get('score') as JSString).toDart, '0.6667');
    expect(registry.snapshot().single.state, {'value': .6667});
    expect(await setScore('2'), AgentStatus.completed);
    expect(registry.snapshot().single.state, {'value': 2});
    expect(await setScore(2), AgentStatus.completed);
    expect(await setScore(null), AgentStatus.completed);
  });

  testClient('radio indicators retain their visual state through a CSS exit', (
    tester,
  ) async {
    final c = RadioController(['a', 'b'], initial: 'a');
    tester.pumpComponent(
      div([
        Component.element(
          tag: 'style',
          children: [
            .text(
              '@keyframes radioExit{to{opacity:0}} [data-slot=radio-indicator][data-unchecked]{animation:radioExit 10s linear}',
            ),
          ],
        ),
        SdkRadioGroup(
          id: 'radio-indicators',
          label: 'Choice',
          controller: c,
          itemBuilder: (value, _) => .text(value.toUpperCase()),
          indicatorBuilder: (_, _) => .text('Selected'),
        ),
      ]),
    );
    await pumpEventQueue();
    final group = web.document.getElementById('radio-indicators')!;
    final previous =
        group.querySelector('[data-slot=radio-indicator]') as web.HTMLElement;
    final second =
        group.querySelector('input[value=b]') as web.HTMLInputElement;
    second.click();
    await pumpEventQueue();
    expect(c.value, 'b');
    expect(previous.isConnected, true);
    expect(previous.hasAttribute('data-unchecked'), true);
    expect(previous.getAttribute('aria-hidden'), 'true');
    expect(
      group
          .querySelectorAll('[data-slot=radio-indicator][data-checked]')
          .length,
      1,
    );
    for (final animation in previous.getAnimations().toDart) {
      animation.finish();
    }
    await pumpEventQueue();
    expect(previous.isConnected, false);
  });
  testClient(
    'half stars share a visual item, submit the score and clear an already selected radio',
    (tester) async {
      final c = RatingController(step: .5, deselectable: true);
      tester.pumpComponent(
        form(id: 'review', [
          SdkRating.stars(
            id: 'rating',
            label: 'Stars',
            controller: c,
            name: 'score',
            starBuilder: (star) => span([.text('★')]),
          ),
        ]),
      );
      await pumpEventQueue();
      final root = web.document.getElementById('rating')!;
      expect(root.querySelectorAll('[data-slot="rating-item"]').length, 5);
      expect(root.querySelectorAll('input[type=radio]').length, 10);
      final half =
          root.querySelector('input[value="2.5"]') as web.HTMLInputElement;
      half.click();
      await pumpEventQueue();
      expect(c.value, 2.5);
      expect(
        root.querySelector('[data-partial]')!.hasAttribute('data-checked'),
        true,
      );
      final formNode =
          web.document.getElementById('review') as web.HTMLFormElement;
      expect((web.FormData(formNode).get('score') as JSString).toDart, '2.5');
      half.click();
      await pumpEventQueue();
      expect(c.value, null);
      expect(half.checked, false);
      expect(web.FormData(formNode).has('score'), false);
    },
  );
}
