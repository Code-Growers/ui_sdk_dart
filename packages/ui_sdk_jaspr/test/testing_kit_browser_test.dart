@TestOn('browser')
library;

// Ported from upstream packages/core/test/testing-kit.test.ts and
// testing-settle.test.ts: the testing kit, driving our Jaspr components the
// way its docs show, with a person's keys and pointer. Upstream mounts a
// primitive from markup; here `mountView` mounts a component, and the
// reasons a controller hands its callback stand in for upstream's change
// reasons. checkServer cases have no counterpart (see docs/parity/infra.md).

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/testing.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

const _names = {
  'a': 'Account',
  'b': 'Password',
  'c': 'Billing',
  'intro': 'Intro',
  'verse': 'Verse',
  'chorus': 'Chorus',
};

Component _tabs(TabsController controller, {bool keepMounted = true}) =>
    SdkTabs(
      id: 'settings',
      label: 'Settings',
      controller: controller,
      keepMounted: keepMounted,
      tabLabel: (value) => _names[value]!,
      panel: (value) => .text('${_names[value]} panel'),
    );

Component _playlist(ReorderController controller) => SdkReorderList(
  id: 'playlist',
  label: 'Playlist',
  controller: controller,
  itemBuilder: (key) =>
      div(attributes: {'style': 'height:40px'}, [.text(_names[key]!)]),
);

// A component whose arrows change a count, or an alignment, the same way in
// either reading direction, as a component that ignores the direction does.
Component _keyed(String role, void Function(String key) onKey) => div(
  attributes: {'tabindex': '0', 'role': role},
  events: {'keydown': (event) => onKey((event as web.KeyboardEvent).key)},
  [.text('Fixed')],
);

final _views = <MountedView>[];

Future<MountedView> _mount(Component component) async {
  final view = await mountView(component);
  _views.add(view);
  return view;
}

void main() {
  tearDown(() {
    for (final view in _views) {
      view.unmount();
    }
    _views.clear();
    web.document.documentElement!.removeAttribute('dir');
    web.document.body!.textContent = '';
  });

  testClient("tabs move with the arrow keys, as a person's keyboard changes", (
    _,
  ) async {
    final reasons = <(TabChangeReason, ChangeSource)>[];
    final tabs = TabsController(
      ['a', 'b'],
      initial: 'a',
      onChange: (change) => reasons.add((change.reason, currentChangeSource)),
    );
    final view = await _mount(_tabs(tabs, keepMounted: false));
    await view.keys(['Tab']);
    expect(web.document.activeElement, view.find('#settings-tab-a'));
    await view.keys(['ArrowRight']);
    expect(tabs.selected, 'b');
    expect(reasons.last, (
      TabChangeReason.listNavigation,
      ChangeSource.keyboard,
    ));
    final change = view.changes.last;
    expect(change.key, 'value');
    expect(change.value, 'b');
    expect(change.source, ChangeSource.keyboard);
    await view.settle();
    expect(view.find('#settings-panel-b')?.isConnected, isTrue);
    expect(view.find('#settings-panel-a'), isNull);
  });

  testClient('a click selects with the mouse as its source', (_) async {
    final reasons = <(TabChangeReason, ChangeSource)>[];
    final tabs = TabsController(
      ['a', 'b'],
      initial: 'a',
      onChange: (change) => reasons.add((change.reason, currentChangeSource)),
    );
    final view = await _mount(_tabs(tabs));
    await view.click(view.find('#settings-tab-b')!);
    expect(tabs.selected, 'b');
    expect(reasons.last, (TabChangeReason.itemPress, ChangeSource.mouse));
    final change = view.changes.last;
    expect(change.key, 'value');
    expect(change.value, 'b');
    expect(change.source, ChangeSource.mouse);
  });

  testClient('Enter on a button clicks it with the keyboard as its source', (
    _,
  ) async {
    final menu = SdkMenuController([MenuEntry('a', 'A')]);
    final view = await _mount(
      SdkMenu(id: 'actions', label: 'Actions', controller: menu),
    );
    await view.keys(['Tab', 'Enter']);
    expect(menu.open, isTrue);
    final open = view.changes.firstWhere((change) => change.key == 'open');
    expect(open.value, true);
    expect(open.source, ChangeSource.keyboard);
  });

  testClient('Tab from elsewhere in the page goes into the markup', (_) async {
    final before = web.document.createElement('button') as web.HTMLElement
      ..textContent = 'Before';
    final between = web.document.createElement('button') as web.HTMLElement
      ..textContent = 'Between';
    web.document.body!.prepend(before);
    before.after(between);
    before.focus();
    final view = await _mount(_tabs(TabsController(['a'], initial: 'a')));
    expect(web.document.activeElement, before);
    await view.keys(['Tab']);
    expect(web.document.activeElement, view.find('#settings-tab-a'));
  });

  testClient('a playlist reorders from the keyboard and announces it', (
    _,
  ) async {
    final changes = <ReorderChange>[];
    final playlist = ReorderController(
      initial: ['intro', 'verse', 'chorus'],
      onChange: changes.add,
    );
    final view = await _mount(_playlist(playlist));
    await view.keys(['Tab', 'Space', 'ArrowDown', 'Space']);
    expect(playlist.value, ['verse', 'intro', 'chorus']);
    expect(changes.last.reason, ReorderReason.moveKey);
    expect(changes.last.details.source, ChangeSource.keyboard);
    expect(view.announced.last, 'Dropped Intro at position 2 of 3.');
  });

  testClient('a playlist reorders by a drag past the threshold', (_) async {
    final changes = <ReorderChange>[];
    final playlist = ReorderController(
      initial: ['intro', 'verse', 'chorus'],
      onChange: changes.add,
    );
    final view = await _mount(_playlist(playlist));
    await view.drag(
      view.find('[data-reorder-item="chorus"]')!,
      to: view.find('[data-reorder-item="intro"]')!,
    );
    expect(playlist.value, ['chorus', 'intro', 'verse']);
    expect(changes.last.reason, ReorderReason.drag);
    expect(changes.last.details.source, ChangeSource.mouse);
  });

  testClient('tabs follow the reading direction', (_) async {
    await checkDirection(
      () => _tabs(TabsController(['a', 'b', 'c'], initial: 'a')),
    );
  });

  // The kit found that the sortable's arrows never moved focus in a list: its
  // `move` only handled grids, and a `move` replaces the arrow keys.
  testClient('a horizontal playlist follows the reading direction', (_) async {
    await checkDirection(
      () => _playlist(
        ReorderController(
          initial: ['intro', 'verse', 'chorus'],
          orientation: ReorderOrientation.horizontal,
        ),
      ),
    );
  });

  testClient('checkDirection fails when arrows ignore the direction', (
    _,
  ) async {
    var index = 0;
    await expectLater(
      checkDirection(() {
        index = 0;
        return _keyed('slider', (key) {
          if (key == 'ArrowRight') index++;
          if (key == 'ArrowLeft') index--;
        });
      }, state: () => index),
      throwsA(
        isA<CheckDirectionError>().having(
          (error) => error.message,
          'message',
          contains('ArrowLeft right to left leaves state'),
        ),
      ),
    );
  });

  testClient('a slider follows the reading direction', (_) async {
    await checkDirection(
      () => SdkSlider(
        id: 'volume',
        controller: SliderController(initial: [40]),
        thumbLabel: (_) => 'Volume',
      ),
    );
  });

  testClient(
    "checkDirection puts the page's direction back when mounting throws",
    (_) async {
      await expectLater(
        checkDirection(() => throw StateError('broken bind')),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'broken bind',
          ),
        ),
      );
      expect(web.document.documentElement!.getAttribute('dir'), isNull);
    },
  );

  testClient(
    'checks of the reading direction at once each get the page to themselves',
    (_) async {
      final html = web.document.documentElement!;
      html.setAttribute('dir', 'ltr');
      try {
        await Future.wait([
          checkDirection(
            () => _tabs(TabsController(['a', 'b', 'c'], initial: 'a')),
          ),
          checkDirection(
            () => _tabs(TabsController(['a', 'b', 'c'], initial: 'b')),
          ),
        ]);
        expect(html.getAttribute('dir'), 'ltr');
      } finally {
        html.removeAttribute('dir');
      }
    },
  );

  testClient(
    'a toolbar follows the reading direction, though its tab stop is a generated id',
    (_) async {
      await checkDirection(
        () => SdkToolbar(
          id: 'format',
          label: 'Format',
          controller: ToolbarController(const [
            ToolbarItem.button('bold', 'Bold'),
            ToolbarItem.button('italic', 'Italic'),
            ToolbarItem.button('underline', 'Underline'),
          ]),
        ),
      );
    },
  );

  testClient(
    'checkDirection compares values named left and right as they are',
    (_) async {
      await checkDirection(
        () => SdkRadioGroup<String>(
          id: 'align',
          label: 'Align',
          controller: RadioController([
            'left',
            'center',
            'right',
          ], initial: 'center'),
          itemBuilder: (value, _) => .text(
            const {
              'left': 'Left',
              'center': 'Center',
              'right': 'Right',
            }[value]!,
          ),
        ),
      );
      var align = 'center';
      await expectLater(
        checkDirection(() {
          align = 'center';
          return _keyed('group', (key) {
            if (key == 'ArrowRight') align = 'right';
            if (key == 'ArrowLeft') align = 'left';
          });
        }, state: () => align),
        throwsA(
          isA<CheckDirectionError>().having(
            (error) => error.message,
            'message',
            contains('ArrowLeft right to left leaves state'),
          ),
        ),
      );
    },
  );

  // Ported from upstream packages/core/test/testing-settle.test.ts.
  testClient('settle waits for a frame scheduled after an event', (_) async {
    var ran = false;
    web.window.requestAnimationFrame(
      ((num _) {
        ran = true;
      }).toJS,
    );
    await settle();
    expect(ran, isTrue);
  });
}
