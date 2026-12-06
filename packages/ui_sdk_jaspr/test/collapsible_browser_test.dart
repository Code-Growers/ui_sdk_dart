@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;
import 'package:universal_web/js_interop.dart';

void main() {
  Future<void> waitUntil(bool Function() ready) async {
    for (var i = 0; i < 200 && !ready(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(ready(), true);
  }

  for (final accordion in [false, true]) {
    testClient(
      'aria-controls follows the panel through exit and reversal (accordion=$accordion)',
      (tester) async {
        final collapse = CollapsibleController(),
            sections = AccordionController(['data'], initial: ['data']);
        final css = web.HTMLStyleElement()
          ..textContent =
              '@keyframes reference-exit { from {opacity:1} to {opacity:0} } [data-ending-style] { animation:reference-exit 10s linear }';
        web.document.head!.append(css);
        addTearDown(() => css.remove());
        tester.pumpComponent(
          accordion
              ? SdkAccordion(
                  id: 'references',
                  controller: sections,
                  triggerBuilder: (_, _) => .text('Details'),
                  panelBuilder: (_) => .text('Contents'),
                )
              : SdkCollapsible(
                  id: 'references',
                  controller: collapse,
                  defaultOpen: true,
                  trigger: .text('Details'),
                  content: .text('Contents'),
                ),
        );
        await pumpEventQueue();
        final trigger = web.document.querySelector('[aria-expanded]')!;
        final id = trigger.getAttribute('aria-controls')!;
        final panel = web.document.getElementById(id)!;
        void open(bool next) {
          if (accordion) {
            if (next) {
              sections.open('data');
            } else {
              sections.close('data');
            }
          } else {
            collapse.setOpen(next);
          }
        }

        open(false);
        await waitUntil(() => panel.hasAttribute('data-ending-style'));
        expect(trigger.getAttribute('aria-expanded'), 'false');
        expect(trigger.getAttribute('aria-controls'), id);
        open(true);
        await waitUntil(() => !panel.hasAttribute('data-ending-style'));
        expect(trigger.getAttribute('aria-controls'), id);
        expect(web.document.getElementById(id), panel);
        open(false);
        await waitUntil(() => panel.getAnimations().toDart.isNotEmpty);
        panel.getAnimations().toDart.single.finish();
        await waitUntil(() => web.document.getElementById(id) == null);
        expect(trigger.hasAttribute('aria-controls'), false);
        expect(trigger.isConnected, true);
      },
    );
  }

  testClient(
    'opening measures the panel, then releases both axes to follow its content',
    (tester) async {
      final c = CollapsibleController(), completed = <bool>[];
      final css = web.HTMLStyleElement()
        ..textContent = """
      #fit {height:var(--collapsible-panel-height); width:var(--collapsible-panel-width); display:inline-block;
            overflow:hidden; transition:height 10s linear, width 10s linear}
      #fit[data-starting-style], #fit[data-ending-style] {height:0; width:0}
    """;
      web.document.head!.append(css);
      addTearDown(() => css.remove());
      tester.pumpComponent(
        SdkCollapsible(
          id: 'fit',
          controller: c,
          trigger: .text('Details'),
          onOpenChangeComplete: completed.add,
          content: div(
            id: 'fit-body',
            attributes: {'style': 'width:150px;height:80px'},
            [],
          ),
        ),
      );
      await pumpEventQueue();
      c.open();
      await waitUntil(
        () =>
            web.document
                .getElementById('fit')
                ?.getAnimations()
                .toDart
                .isNotEmpty ==
            true,
      );
      final el = web.document.getElementById('fit') as web.HTMLElement;
      String size(String axis) =>
          el.style.getPropertyValue('--collapsible-panel-$axis');
      expect((size('width'), size('height')), ('150px', '80px'));
      for (final animation in el.getAnimations().toDart) {
        animation.finish();
      }
      await waitUntil(() => completed.isNotEmpty);
      expect(completed, [true]);
      expect((size('width'), size('height')), ('auto', 'auto'));
      final body = web.document.getElementById('fit-body') as web.HTMLElement;
      body.style
        ..width = '170px'
        ..height = '100px';
      expect((el.offsetWidth, el.offsetHeight), (170, 100));
      c.close();
      await waitUntil(() => el.hasAttribute('data-ending-style'));
      expect((size('width'), size('height')), ('170px', '100px'));
      for (final animation in el.getAnimations().toDart) {
        animation.finish();
      }
      await waitUntil(() => completed.length == 2);
      expect(completed, [true, false]);
    },
  );

  for (final accordion in [false, true]) {
    testClient(
      'opening paints the starting style and reversing keeps the current opacity (accordion=$accordion)',
      (tester) async {
        final completed = <bool>[];
        final css = web.HTMLStyleElement()
          ..textContent = """
        .disclosure-motion [data-slot="accordion-panel"], .disclosure-motion [data-slot="collapsible-panel"] {transition:opacity 10s linear; opacity:1}
        .disclosure-motion [data-starting-style], .disclosure-motion [data-ending-style] {opacity:0}
      """;
        web.document.head!.append(css);
        addTearDown(() => css.remove());
        tester.pumpComponent(
          div(classes: 'disclosure-motion', [
            if (accordion)
              SdkAccordion(
                id: 'transition',
                controller: AccordionController(['a']),
                keepMounted: true,
                triggerBuilder: (_, _) => .text('Details'),
                panelBuilder: (_) => .text('Body'),
                onItemChangeComplete: (_, open) => completed.add(open),
              )
            else
              SdkCollapsible(
                id: 'transition',
                trigger: .text('Details'),
                content: .text('Body'),
                onOpenChangeComplete: completed.add,
              ),
          ]),
        );
        await pumpEventQueue();
        final trigger = web.document.querySelector(
          '.disclosure-motion [aria-expanded]',
        ) as web.HTMLElement;
        web.HTMLElement? panel() => web.document.getElementById(
          accordion ? 'transition-a-panel' : 'transition',
        ) as web.HTMLElement?;
        final startOpacity = Completer<String>();
        final observer =
            web.MutationObserver(
              (() {
                final el = panel();
                if (!startOpacity.isCompleted &&
                    el?.hasAttribute('data-starting-style') == true) {
                  startOpacity.complete(
                    web.window.getComputedStyle(el!).opacity,
                  );
                }
              }).toJS,
            )..observe(
              trigger.parentElement!.closest('.disclosure-motion')!,
              web.MutationObserverInit(
                attributes: true,
                childList: true,
                subtree: true,
              ),
            );
        addTearDown(() => observer.disconnect());
        trigger.click();
        expect(
          await startOpacity.future.timeout(const Duration(seconds: 2)),
          '0',
        );
        final el = panel()!;
        await waitUntil(() => !el.hasAttribute('data-starting-style'));
        final opening = el.getAnimations().toDart.single;
        // A pending CSS transition can replace a seek when playback starts.
        await opening.ready.toDart;
        opening.currentTime = 5000.toJS;
        double opacity() =>
            double.parse(web.window.getComputedStyle(el).opacity);
        expect(opacity(), closeTo(0.5, 0.1));
        trigger.click();
        await waitUntil(() => el.hasAttribute('data-ending-style'));
        expect(opacity(), closeTo(0.5, 0.1));
        expect(completed, isEmpty);
        trigger.click();
        await waitUntil(
          () =>
              el.hasAttribute('data-open') &&
              !el.hasAttribute('data-starting-style'),
        );
        expect(opacity(), closeTo(0.5, 0.1));
        el.getAnimations().toDart.single.finish();
        await waitUntil(() => completed.isNotEmpty);
        expect(completed, [true]);
        expect(opacity(), 1);
      },
    );
  }

  for (final accordion in [false, true]) {
    testClient(
      'an initially open panel skips its opening animation and a later opening plays it (accordion=$accordion)',
      (tester) async {
        final collapse = CollapsibleController();
        final section = AccordionController(['a'], initial: ['a']);
        final completed = <bool>[];
        final css = web.HTMLStyleElement()
          ..textContent = """
        @keyframes mount-expand { from {opacity:0} to {opacity:1} }
        [data-slot="accordion-panel"][data-open], [data-slot="collapsible-panel"][data-open] {animation:mount-expand 15s linear both}
      """;
        web.document.head!.append(css);
        addTearDown(() => css.remove());
        tester.pumpComponent(
          accordion
              ? SdkAccordion(
                  id: 'initial',
                  controller: section,
                  triggerBuilder: (_, _) => .text('Details'),
                  panelBuilder: (_) => .text('Body'),
                  onItemChangeComplete: (_, open) => completed.add(open),
                )
              : SdkCollapsible(
                  id: 'initial',
                  defaultOpen: true,
                  controller: collapse,
                  onOpenChangeComplete: completed.add,
                  trigger: .text('Details'),
                  content: .text('Body'),
                ),
        );
        final firstFrame = Completer<void>();
        web.window.requestAnimationFrame(
          ((num _) => firstFrame.complete()).toJS,
        );
        await firstFrame.future;
        await pumpEventQueue();
        web.Element panel() => web.document.getElementById(
          accordion ? 'initial-a-panel' : 'initial',
        )!;
        expect(
          panel().getAnimations().toDart.every(
            (a) => a.playState == 'finished',
          ),
          true,
        );
        expect(web.window.getComputedStyle(panel()).opacity, '1');
        expect(completed, isEmpty);
        if (accordion) {
          section.close('a');
        } else {
          collapse.close();
        }
        await pumpEventQueue();
        if (accordion) {
          section.open('a');
        } else {
          collapse.open();
        }
        await pumpEventQueue();
        expect(completed, [false]);
        final animation = panel().getAnimations().toDart.single;
        expect(animation.playState, 'running');
        animation.finish();
        await pumpEventQueue();
        expect(completed, [false, true]);
      },
    );
  }

  testClient(
    'closing releases only the inert attribute supplied by the panel',
    (tester) async {
      final collapse = CollapsibleController();
      final css = web.HTMLStyleElement()
        ..textContent = """
      @keyframes inert-exit { from {opacity:1} to {opacity:0} }
      #inert-panel[data-ending-style] { animation:inert-exit 10s linear }
    """;
      web.document.head!.append(css);
      addTearDown(() => css.remove());
      tester.pumpComponent(
        SdkCollapsible(
          id: 'inert-panel',
          controller: collapse,
          defaultOpen: true,
          keepMounted: true,
          trigger: .text('Details'),
          content: .text('Body'),
        ),
      );
      await pumpEventQueue();
      final panel = web.document.getElementById('inert-panel')!;
      for (final ownerWrites in [false, true]) {
        collapse.close();
        await pumpEventQueue();
        expect(panel.hasAttribute('inert'), true);
        if (ownerWrites) panel.setAttribute('inert', '');
        panel.getAnimations().toDart.single.finish();
        await pumpEventQueue();
        expect(panel.hasAttribute('hidden'), true);
        expect(panel.hasAttribute('inert'), ownerWrites);
        collapse.open();
        await pumpEventQueue();
        expect(panel.hasAttribute('inert'), ownerWrites);
      }
    },
  );

  // A paused animation the exit starts doesn't hold it, as upstream's
  // "a paused animation inside doesn't hold the exit".
  for (final paused in [false, true]) {
    testClient(
      paused
          ? "a paused child exit doesn't hold its panel"
          : 'a child exit holds its panel until completion',
      (tester) async {
        final collapse = CollapsibleController();
        final changes = <bool>[];
        final css = web.HTMLStyleElement()
          ..textContent =
              """
        @keyframes child-exit { from {opacity:1} to {opacity:0} }
        #child-motion[data-ending-style] .leaving { animation:child-exit ${paused ? '120ms linear paused' : '5s linear'} }
        #child-motion .decoration { animation:child-exit 30s linear infinite }
      """;
        web.document.head!.append(css);
        addTearDown(() => css.remove());
        tester.pumpComponent(
          SdkCollapsible(
            id: 'child-motion',
            defaultOpen: true,
            controller: collapse,
            trigger: .text('Details'),
            onOpenChangeComplete: changes.add,
            content: div([
              span(classes: 'leaving', [.text('Panel content')]),
              span(classes: 'decoration', []),
            ]),
          ),
        );
        await pumpEventQueue();
        collapse.close();
        if (paused) {
          for (var i = 0; i < 4 && changes.isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 16));
          }
        } else {
          await pumpEventQueue();
          final panel = web.document.getElementById('child-motion')!;
          expect(panel.hasAttribute('inert'), true);
          expect(changes, isEmpty);
          panel
              .querySelector('.leaving')!
              .getAnimations()
              .toDart
              .single
              .finish();
        }
        await pumpEventQueue();
        expect(web.document.getElementById('child-motion'), isNull);
        expect(changes, [false]);
      },
    );
  }

  for (final accordion in [false, true]) {
    testClient(
      'closing a panel restores focus only from its contents (accordion=$accordion)',
      (tester) async {
        final section = AccordionController(['a'], initial: ['a']);
        final collapse = CollapsibleController();
        final content = button(id: 'nested', [.text('Inside')]);
        tester.pumpComponent(
          div([
            button(id: 'outside', [.text('Outside')]),
            if (accordion)
              SdkAccordion(
                id: 'fold',
                controller: section,
                triggerBuilder: (_, _) => .text('Details'),
                panelBuilder: (_) => content,
              )
            else
              SdkCollapsible(
                id: 'fold',
                defaultOpen: true,
                controller: collapse,
                trigger: .text('Details'),
                content: content,
              ),
          ]),
        );
        await pumpEventQueue();
        final trigger = web.document.querySelector('[aria-expanded]')!;
        final outside =
            web.document.getElementById('outside') as web.HTMLElement;
        (web.document.getElementById('nested') as web.HTMLElement).focus();
        if (accordion) {
          section.close('a');
        } else {
          collapse.close();
        }
        await pumpEventQueue();
        expect(web.document.activeElement, trigger);
        if (accordion) {
          section.open('a');
        } else {
          collapse.open();
        }
        await pumpEventQueue();
        outside.focus();
        if (accordion) {
          section.close('a');
        } else {
          collapse.close();
        }
        await pumpEventQueue();
        expect(web.document.activeElement, outside);
      },
    );
  }

  testClient(
    'fragment navigation restores a vetoed panel and reveals an accepted match',
    (tester) async {
      final original = web.window.location.href;
      addTearDown(() => web.window.history.replaceState(null, '', original));
      final c = CollapsibleController();
      final causes = <DisclosureReason>[], completed = <bool>[];
      final css = web.HTMLStyleElement()
        ..textContent = """
        @keyframes find-expand { from {opacity:0} to {opacity:1} }
        #find-panel[data-open] {animation:find-expand 15s linear both}
      """;
      web.document.head!.append(css);
      addTearDown(() => css.remove());
      var veto = true;
      tester.pumpComponent(
        SdkCollapsible(
          id: 'find-panel',
          onOpenChangeComplete: completed.add,
          controller: c,
          hiddenUntilFound: true,
          trigger: .text('Details'),
          content: div([
            span(id: 'vetoed-target', [.text('First match')]),
            span(id: 'accepted-target', [.text('Second match')]),
          ]),
          onChange: (event) {
            causes.add(event.reason);
            if (veto) event.cancel();
          },
        ),
      );
      await pumpEventQueue();
      final panel = web.document.getElementById('find-panel')!;
      Future<void> navigate(String target, int expectedRequests) async {
        web.window.location.hash = target;
        for (var i = 0; i < 80 && causes.length < expectedRequests; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
        await pumpEventQueue();
        expect(causes.length, expectedRequests);
      }

      await navigate('vetoed-target', 1);
      expect(c.isOpen, false);
      expect(panel.getAttribute('hidden'), 'until-found');
      veto = false;
      c.open();
      await pumpEventQueue();
      expect(completed, isEmpty);
      final opening = panel.getAnimations().toDart.single;
      expect(opening.playState, 'running');
      opening.finish();
      await pumpEventQueue();
      c.close();
      await pumpEventQueue();
      await navigate('accepted-target', 4);
      expect(c.isOpen, true);
      expect(panel.hasAttribute('hidden'), false);
      expect(completed, [true, false, true]);
      expect(web.window.getComputedStyle(panel).opacity, '1');
      expect(
        (panel as web.HTMLElement).style.getPropertyValue(
          '--collapsible-panel-height',
        ),
        'auto',
      );
      expect(causes, [
        DisclosureReason.findInPage,
        DisclosureReason.imperative,
        DisclosureReason.imperative,
        DisclosureReason.findInPage,
      ]);
    },
  );
  for (final closeFirst in [false, true]) {
    testClient(
      'exit measures rows added with the close (close first: $closeFirst)',
      (tester) async {
        final controller = CollapsibleController();
        final css = web.HTMLStyleElement()
          ..textContent = """
        @keyframes row-fold { from { height:var(--collapsible-panel-height) } to { height:0 } }
        #rows[data-ending-style] { animation:row-fold 30s linear; overflow:hidden }
      """;
        web.document.head!.append(css);
        addTearDown(() => css.remove());
        var rows = 2;
        tester.pumpComponent(
          StatefulBuilder(
            builder: (_, setState) => div([
              button(
                id: 'close-rows',
                onClick: () {
                  if (closeFirst) controller.close();
                  setState(() => rows++);
                  if (!closeFirst) controller.close();
                },
                [.text('Finish')],
              ),
              SdkCollapsible(
                id: 'rows',
                defaultOpen: true,
                controller: controller,
                keepMounted: true,
                trigger: .text('Details'),
                content: div([
                  for (var i = 0; i < rows; i++)
                    div(
                      attributes: {'style': 'height:28px'},
                      [.text('Row $i')],
                    ),
                ]),
              ),
            ]),
          ),
        );
        await pumpEventQueue();
        final el = web.document.getElementById('rows') as web.HTMLElement;
        String height() =>
            el.style.getPropertyValue('--collapsible-panel-height');
        expect(height(), 'auto');
        expect(el.scrollHeight, 56);
        (web.document.getElementById('close-rows') as web.HTMLElement).click();
        await pumpEventQueue();
        expect(height(), '84px');
        final animations = el.getAnimations().toDart;
        expect(animations, isNotEmpty);
        for (final animation in animations) {
          animation.finish();
        }
        await pumpEventQueue();
        expect(el.hasAttribute('hidden'), isTrue);
        expect(height(), '0px');
      },
    );
  }
  testClient(
    'closing CSS animation retains the panel until completion, including after reopening',
    (tester) async {
      final c = CollapsibleController();
      final complete = <bool>[];
      final css = web.HTMLStyleElement()
        ..textContent =
            '@keyframes panel-test-exit { from {opacity:1} to {opacity:0} } #motion[data-ending-style]{animation:panel-test-exit 30s linear}';
      web.document.head!.append(css);
      addTearDown(() => css.remove());
      tester.pumpComponent(
        SdkCollapsible(
          id: 'motion',
          defaultOpen: true,
          keepMounted: false,
          controller: c,
          onOpenChangeComplete: complete.add,
          trigger: .text('Details'),
          content: .text('Body'),
        ),
      );
      await pumpEventQueue();
      c.close();
      await pumpEventQueue();
      final panel = web.document.getElementById('motion') as web.HTMLElement;
      expect(panel.hasAttribute('inert'), true);
      expect(panel.getAnimations().toDart, isNotEmpty);
      c.open();
      await pumpEventQueue();
      expect(complete, [true]);
      expect(
        panel.style.getPropertyValue('--collapsible-panel-height'),
        isNotEmpty,
      );
      c.close();
      await pumpEventQueue();
      for (final animation in panel.getAnimations().toDart) {
        animation.finish();
      }
      await pumpEventQueue();
      expect(complete, [true, false]);
      expect(web.document.getElementById('motion'), isNull);
    },
  );
  testClient(
    'controlled accordion search completes at once and later items animate',
    (tester) async {
      final completions = <String>[];
      final css = web.HTMLStyleElement()
        ..textContent =
            '@keyframes slow-section {from{opacity:0}to{opacity:1}} [data-slot="accordion-panel"][data-open]{animation:slow-section 30s linear}';
      web.document.head!.append(css);
      addTearDown(() => css.remove());
      late AccordionController sections;
      tester.pumpComponent(
        Builder(
          builder: (context) {
            sections = AccordionController(
              ['a', 'b'],
              multiple: true,
              controlled: true,
              onChange: (change) => context.binding.addPostFrameCallback(
                () => sections.syncValue(change.value),
              ),
            );
            return SdkAccordion(
              id: 'controlled',
              controller: sections,
              hiddenUntilFound: true,
              triggerBuilder: (key, _) => .text(key),
              panelBuilder: (key) => .text('Contents $key'),
              onItemChangeComplete: (key, open) =>
                  completions.add('$key:$open'),
            );
          },
        ),
      );
      await pumpEventQueue();
      final a = web.document.getElementById('controlled-a-panel')!;
      a.dispatchEvent(web.Event('beforematch'));
      await waitUntil(() => a.hasAttribute('data-open'));
      await pumpEventQueue();
      expect(completions, ['a:true']);
      sections.syncValue(['a', 'b']);
      final b = web.document.getElementById('controlled-b-panel')!;
      await waitUntil(() => b.getAnimations().toDart.isNotEmpty);
      expect(completions, ['a:true']);
      b.getAnimations().toDart.single.finish();
      await waitUntil(() => completions.length == 2);
      expect(completions, ['a:true', 'b:true']);
    },
  );

  testClient(
    'a controlled panel skips motion when its owner accepts a search on the next render',
    (tester) async {
      final completions = <bool>[];
      final css = web.HTMLStyleElement()
        ..textContent =
            '@keyframes slow-open {from{opacity:0}to{opacity:1}} #controlled-match[data-open]{animation:slow-open 30s linear}';
      web.document.head!.append(css);
      addTearDown(() => css.remove());
      bool expanded = false;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (context, setState) => SdkCollapsible(
            id: 'controlled-match',
            expanded: expanded,
            hiddenUntilFound: true,
            trigger: .text('Details'),
            content: .text('Needle'),
            onChange: (change) {
              context.binding.addPostFrameCallback(() {
                setState(() => expanded = change.value);
              });
            },
            onOpenChangeComplete: completions.add,
          ),
        ),
      );
      await pumpEventQueue();
      final panel =
          web.document.getElementById('controlled-match') as web.HTMLElement;
      panel.dispatchEvent(web.Event('beforematch'));
      await waitUntil(() => panel.hasAttribute('data-open'));
      await pumpEventQueue();
      expect(completions, [true]);
      expect(panel.getAnimations().toDart, isEmpty);
    },
  );

  testClient(
    'a press focuses its trigger and delivers the original event, including on veto',
    (tester) async {
      final changes = <CollapsibleChange>[];
      web.Element? focusAtRequest;
      tester.pumpComponent(
        SdkCollapsible(
          id: 'events',
          hiddenUntilFound: true,
          trigger: .text('Details'),
          content: .text('Needle'),
          onChange: (change) {
            changes.add(change);
            focusAtRequest = web.document.activeElement;
            change.cancel();
          },
        ),
      );
      await pumpEventQueue();
      final trigger = web.document.querySelector(
        '[aria-controls="events"]',
      ) as web.HTMLElement;
      final click = web.MouseEvent('click');
      trigger.dispatchEvent(click);
      expect(focusAtRequest, trigger);
      expect(changes.single.event, click);
      expect(changes.single.reason, DisclosureReason.triggerPress);
      expect(changes.single.source, ChangeSource.programmatic);
      final match = web.Event('beforematch');
      final panel = web.document.getElementById('events')!;
      panel.dispatchEvent(match);
      expect(changes.last.event, match);
      expect(changes.last.reason, DisclosureReason.findInPage);
      expect(panel.getAttribute('hidden'), 'until-found');
    },
  );

  testClient('find-in-page and imperative calls reveal a disabled disclosure', (
    tester,
  ) async {
    final c = CollapsibleController();
    final causes = <DisclosureReason>[];
    tester.pumpComponent(
      SdkCollapsible(
        id: 'panel',
        controller: c,
        disabled: true,
        hiddenUntilFound: true,
        onChange: (e) => causes.add(e.reason),
        trigger: .text('Reveal'),
        content: span([.text('Needle')]),
      ),
    );
    await pumpEventQueue();
    final panel = web.document.getElementById('panel')!;
    final trigger = web.document.querySelector(
      '[aria-controls="panel"]',
    ) as web.HTMLButtonElement;
    expect(panel.getAttribute('hidden'), 'until-found');
    trigger.click();
    expect(c.isOpen, false);
    panel.dispatchEvent(web.Event('beforematch'));
    await pumpEventQueue();
    expect(panel.hasAttribute('hidden'), false);
    c.close();
    c.focus();
    await pumpEventQueue();
    expect(web.document.activeElement, trigger);
    expect(trigger.getAttribute('aria-expanded'), 'false');
    expect(causes, [DisclosureReason.findInPage, DisclosureReason.imperative]);
  });

  testClient(
    "a clicked trigger that isn't focused takes focus without a focus ring",
    (tester) async {
      tester.pumpComponent(
        SdkCollapsible(
          id: 'ring',
          trigger: .text('Details'),
          content: .text('More'),
        ),
      );
      await pumpEventQueue();
      final trigger =
          web.document.querySelector('[aria-expanded]') as web.HTMLElement;
      // A keyboard user's last key makes script focus visible by default.
      web.document.body!.dispatchEvent(
        web.KeyboardEvent('keydown', web.KeyboardEventInit(key: 'Shift')),
      );
      expect(web.document.activeElement, isNot(trigger));
      trigger.click();
      await pumpEventQueue();
      expect(web.document.activeElement, trigger);
      expect(trigger.matches(':focus-visible'), isFalse);
      expect(trigger.getAttribute('aria-expanded'), 'true');
    },
  );
}
