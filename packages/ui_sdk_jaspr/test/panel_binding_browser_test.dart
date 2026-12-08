@TestOn('browser')
library;

import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  late web.HTMLDivElement panel, content;
  late web.HTMLButtonElement trigger, inside;
  late web.HTMLStyleElement css;
  late bool open, exiting, searchable;
  late PanelOpening opening;
  late List<bool> settled;
  late int exits;
  void Function()? listener, unbind;
  void bind({void Function()? onExited}) {
    unbind = bindPanel(
      panel,
      PanelBinding(
        size: (element, h, w) {
          element.style.setProperty('--height', h);
          element.style.setProperty('--width', w);
        },
        isOpen: () => open,
        isExiting: () => exiting,
        isFindable: () => searchable,
        opening: () => opening,
        trigger: () => trigger,
        reveal: (_) {
          opening = PanelOpening.instant;
          open = true;
          listener!();
        },
        subscribe: (callback) {
          listener = callback;
          return () => listener = null;
        },
        settled: (value) {
          settled.add(value);
        },
        exited: () {
          exits++;
          onExited?.call();
          exiting = false;
          listener?.call();
        },
      ),
    );
  }

  Future<void> waitFor(bool Function() check) async {
    final deadline = DateTime.now().add(const Duration(seconds: 3));
    while (!check() && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 8));
    }
    expect(check(), true);
  }

  setUp(() {
    open = false;
    exiting = false;
    searchable = true;
    opening = PanelOpening.animate;
    exits = 0;
    settled = [];
    panel = web.HTMLDivElement()..id = 'bound-panel';
    content = web.HTMLDivElement()..style.cssText = 'width:120px;height:80px';
    inside = web.HTMLButtonElement();
    content.append(inside);
    panel.append(content);
    trigger = web.HTMLButtonElement();
    css = web.HTMLStyleElement()
      ..textContent = '#bound-panel {width:max-content}';
    web.document.head!.append(css);
    web.document.body!
      ..append(trigger)
      ..append(panel);
    listener = null;
    unbind = null;
  });
  tearDown(() {
    unbind?.call();
    css.remove();
    trigger.remove();
    panel.remove();
  });

  for (final startedHidden in [false, true]) {
    test(
      'a same-task close restores only hidden state owned by the opening ($startedHidden)',
      () {
        searchable = false;
        if (startedHidden) panel.setAttribute('hidden', '');
        bind();
        open = true;
        listener!();
        expect(panel.hasAttribute('hidden'), isFalse);
        open = false;
        listener!();
        expect(panel.hasAttribute('hidden'), startedHidden);
        expect(settled, [false]);
      },
    );
  }

  test(
    'a mounted closed panel handles search, owner updates, and focus return',
    () {
      bind();
      expect(panel.style.getPropertyValue('--height'), '0px');
      expect(panel.getAttribute('hidden'), 'until-found');
      searchable = false;
      listener!();
      expect(panel.getAttribute('hidden'), '');
      searchable = true;
      listener!();
      panel.dispatchEvent(web.Event('beforematch'));
      panel.removeAttribute('hidden'); // The browser reveals a native match.
      expect(settled, [true]);
      expect(panel.style.getPropertyValue('--width'), 'auto');
      inside.focus();
      expect(web.document.activeElement, inside);
      open = false;
      listener!();
      expect(web.document.activeElement, trigger);
      expect(settled, [true, false]);
      expect(exits, 0);
      unbind!();
      expect(listener, isNull);
      panel.dispatchEvent(web.Event('beforematch'));
      expect(open, false);
    },
  );

  test(
    'a custom collapsible binds its public slots through search and exit',
    () async {
      final instance = collapsiblePrimitive.create(
        CollapsibleOptions(onOpenChangeComplete: settled.add),
      );
      final detach = instance.api.registerPanel();
      CollapsiblePanel slot() => instance.parts.panel.resolve(
        const CollapsiblePanelProps(hiddenUntilFound: true),
      );
      unbind = bindPanel(
        panel,
        PanelBinding(
          size: (el, height, width) => el.style.setProperty('--height', height),
          isOpen: () => slot().open,
          isExiting: () => slot().exiting,
          isFindable: () => true,
          opening: () => slot().opening,
          reveal: (event) => slot().reveal(event),
          trigger: () => trigger,
          subscribe: (callback) {
            instance.context.addListener(callback);
            return () => instance.context.removeListener(callback);
          },
          settled: instance.api.settled,
          exited: instance.api.exited,
        ),
      );
      try {
        expect(panel.getAttribute('hidden'), 'until-found');
        panel.dispatchEvent(web.Event('beforematch'));
        panel.removeAttribute('hidden');
        expect(settled, [true]);
        inside.focus();
        expect(instance.parts.trigger.resolve(null).press(), isTrue);
        await waitFor(() => settled.length == 2);
        expect(settled, [true, false]);
        expect(slot().exiting, isFalse);
        expect(panel.getAttribute('hidden'), 'until-found');
        expect(web.document.activeElement, trigger);
      } finally {
        unbind!();
        unbind = null;
        detach();
        instance.dispose();
      }
    },
  );

  test(
    'a custom accordion panel uses the keyed search and completion callbacks',
    () async {
      final sections = AccordionController(
        ['first', 'second'],
        initial: ['second'],
      );
      final instance = accordionPrimitive.create(
        AccordionOptions(
          controller: sections,
          hiddenUntilFound: true,
          onItemChangeComplete: (key, open) {
            expect(key, 'first');
            settled.add(open);
          },
        ),
      );
      final detach = instance.api.registerPanel('first');
      AccordionPanel slot() =>
          instance.parts.panel.resolve(const AccordionPanelProps('first'));
      unbind = bindPanel(
        panel,
        PanelBinding(
          size: (el, h, w) => el.style.setProperty('--height', h),
          isOpen: () => slot().open,
          isExiting: () => slot().exiting,
          isFindable: () => slot().findable,
          opening: () => slot().opening,
          reveal: (event) => slot().reveal(event),
          trigger: () => trigger,
          subscribe: (cb) {
            instance.context.addListener(cb);
            return () => instance.context.removeListener(cb);
          },
          settled: (open) => instance.api.settled('first', open),
          exited: () => instance.api.exited('first'),
        ),
      );
      try {
        expect(panel.getAttribute('hidden'), 'until-found');
        final options = instance.context.options;
        instance.updateOptions(AccordionOptions(controller: sections));
        expect(panel.getAttribute('hidden'), '');
        instance.updateOptions(options);
        expect(panel.getAttribute('hidden'), 'until-found');
        panel.dispatchEvent(web.Event('beforematch'));
        panel.removeAttribute('hidden');
        expect(sections.value, ['first']);
        expect(settled, [true]);
        inside.focus();
        sections.open('second');
        await waitFor(() => settled.length == 2);
        expect(settled, [true, false]);
        expect(panel.getAttribute('hidden'), 'until-found');
        expect(web.document.activeElement, trigger);
      } finally {
        unbind!();
        unbind = null;
        detach();
        instance.dispose();
      }
    },
  );

  test('an exit can unmount its binding before the settled callback', () {
    open = true;
    opening = PanelOpening.mount;
    bind(onExited: () => unbind!());
    exiting = true;
    open = false;
    listener!();
    expect(exits, 1);
    expect(settled, [false]);
    expect(listener, isNull);
  });

  test('mount skips entrance keyframes and never reports an opening', () async {
    css.textContent = css.textContent! + '@keyframes first {from{opacity:0}to{opacity:1}} #bound-panel{animation:first 30s linear}';
    open = true;
    opening = PanelOpening.mount;
    bind();
    expect(panel.style.getPropertyValue('--height'), 'auto');
    await waitFor(() => panel.getAnimations().toDart.isEmpty);
    expect(settled, isEmpty);
  });

  test('opening measures both axes and settles at automatic size', () async {
    css.textContent = css.textContent! + '#bound-panel {transition:opacity 3s;opacity:1} #bound-panel[data-starting-style]{opacity:0}';
    bind();
    open = true;
    listener!();
    expect(panel.hasAttribute('hidden'), false);
    expect(panel.hasAttribute('data-open'), true);
    expect(panel.hasAttribute('data-starting-style'), true);
    expect(panel.style.getPropertyValue('--height'), '80px');
    expect(panel.style.getPropertyValue('--width'), '120px');
    await waitFor(() => !panel.hasAttribute('data-starting-style'));
    for (final a in panel.getAnimations().toDart) {
      a.finish();
    }
    await waitFor(() => settled.isNotEmpty);
    expect(settled, [true]);
    expect(panel.style.getPropertyValue('--height'), 'auto');
  });

  test('content added during a close updates both exit measurements', () async {
    css.textContent = css.textContent! + '@keyframes end {from{opacity:1}to{opacity:0}} #bound-panel[data-ending-style]{animation:end 30s linear}';
    open = true;
    opening = PanelOpening.mount;
    bind();
    inside.focus();
    open = false;
    exiting = true;
    listener!();
    expect(web.document.activeElement, trigger);
    expect(panel.hasAttribute('inert'), true);
    expect(panel.style.getPropertyValue('--height'), '80px');
    content.style.cssText = 'width:180px;height:100px';
    await Future<void>.delayed(Duration.zero);
    expect(panel.style.getPropertyValue('--height'), '100px');
    expect(panel.style.getPropertyValue('--width'), '180px');
    expect(settled, isEmpty);
    panel.getAnimations().toDart.single.finish();
    await waitFor(() => exits == 1);
    expect(settled, [false]);
    expect(panel.style.getPropertyValue('--height'), '0px');
    expect(panel.getAttribute('hidden'), 'until-found');
  });

  test(
    'an interrupted exit and a detached entrance suppress stale callbacks',
    () async {
      css.textContent = css.textContent! + '@keyframes end {from{opacity:1}to{opacity:0}} #bound-panel[data-ending-style]{animation:end 10s linear}';
      open = true;
      opening = PanelOpening.mount;
      bind();
      open = false;
      exiting = true;
      listener!();
      open = true;
      exiting = false;
      opening = PanelOpening.animate;
      listener!();
      expect(panel.hasAttribute('inert'), false);
      expect(panel.hasAttribute('data-starting-style'), true);
      unbind!();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(exits, 0);
      expect(settled, isEmpty);
      expect(panel.hasAttribute('data-starting-style'), false);
    },
  );
}
