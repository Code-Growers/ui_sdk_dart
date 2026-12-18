// Ported from upstream packages/core/test/create-listbox.test.ts. Like
// upstream, it defines a small "picker" primitive whose api keeps a
// `createListbox` behavior, and renders it into a stand-in for the DOM:
// option elements mount (bind their part) while present, in document order,
// and focus moves between the input, the list and the options.
import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

class PickerOptions {
  const PickerOptions({
    this.id = 'p',
    this.focus = ListboxFocus.real,
    this.items,
    this.filter,
    this.loop,
    this.onEnd,
    this.onHighlight,
  });
  final String id;
  final ListboxFocus focus;
  final List<ListEntry<String>>? items;
  final ListFilter<String>? filter;
  final bool? loop;
  final void Function()? onEnd;
  final void Function(String? key, ListHighlightDetails details)? onHighlight;
}

typedef PickerState = ({String query, String? highlighted, String? chosen});

class PickerApi {
  PickerApi(this._context) {
    final options = _context.options;
    listbox = createListbox<PickerState, String>(
      _context,
      id: () => _context.options.id,
      read: (state) => state.highlighted,
      write: (state, key) =>
          (query: state.query, highlighted: key, chosen: state.chosen),
      focus: options.focus,
      items: options.items == null ? null : () => _context.options.items!,
      query: () => _context.state.query,
      filter: () =>
          _context.options.filter ?? const ListFilter<String>.contains(),
      loop: () => _context.options.loop ?? true,
      onEnd: () => _context.options.onEnd?.call(),
      onHighlight: (key, details) =>
          _context.options.onHighlight?.call(key, details),
    );
  }

  final PrimitiveContext<PickerOptions, PickerState> _context;
  late final ListboxBehavior<PickerState, String> listbox;

  void search(String query) {
    final state = _context.state;
    _context.setState((
      query: query,
      highlighted: state.highlighted,
      chosen: state.chosen,
    ));
  }

  void choose(String key) {
    final state = _context.state;
    _context.setState((
      query: state.query,
      highlighted: state.highlighted,
      chosen: key,
    ));
  }
}

typedef KeyHandler = bool Function(String key, {bool meta});
typedef InputView = ({Map<String, String> attrs, KeyHandler keydown});
typedef OptionView = ({
  bool present,
  Map<String, String> attrs,
  KeyHandler keydown,
  void Function() focused,
  void Function() pointermove,
});
typedef PickerParts = ({
  PrimitiveSlot<void, InputView> input,
  PrimitiveSlot<Map<String, Object?>, OptionView> option,
});

final picker =
    PrimitiveDefinition<PickerOptions, PickerState, PickerApi, PickerParts>(
      name: 'picker',
      initial: (_) => (query: '', highlighted: null, chosen: null),
      api: PickerApi.new,
      bindings: (api) => {'option': api.listbox.bind},
      parts: (context, api) => (
        input: PrimitiveSlot<void, InputView>(
          (_) => (
            attrs: {
              'role': 'combobox',
              if (api.listbox.activeId(context.state) case final id?)
                'aria-activedescendant': id,
            },
            keydown: (key, {meta = false}) {
              final highlighted = context.state.highlighted;
              if (key == 'Enter' && highlighted != null) {
                api.choose(highlighted);
                return false;
              }
              return api.listbox.keydown(key, meta: meta);
            },
          ),
        ),
        option: PrimitiveSlot<Map<String, Object?>, OptionView>((props) {
          final option = ListboxOption.fromProps(props);
          return (
            present: api.listbox.shows(option),
            attrs: {
              'role': 'option',
              ...api.listbox.attrs(option, context.state),
              'aria-selected': '${context.state.chosen == option.key}',
            },
            keydown: (key, {meta = false}) =>
                api.listbox.keydown(key, meta: meta),
            focused: () => api.listbox.focused(option.key),
            pointermove: () => api.listbox.highlight(option.key, pointer: true),
          );
        }),
      ),
    );

typedef Picker =
    PrimitiveInstance<PickerOptions, PickerState, PickerApi, PickerParts>;

Future<void> tick() => Future<void>.delayed(Duration.zero);

/// An option element: in the list while its part is present.
class Element {
  Element(this.props);
  final Map<String, Object?> props;
  bool connected = false;
  MountedPrimitivePart? part;
  Map<String, String> attrs = const {};
  String get text => (props['label'] ?? props['value']) as String;
  bool hasAttribute(String name) => attrs.containsKey(name);
}

const input = 'input', list = 'list';

class Rendered {
  Rendered(this.instance, this.options);
  final Picker instance;
  final List<Element> options;
  final cleanups = <void Function()>[];

  /// What has focus: [input], [list], an [Element], or null for the page.
  Object? activeElement;
  Map<String, String> inputAttrs = const {};

  /// The list's scroll, with 30px options in a 100px list.
  double scrollTop = 0;
  void reveal(String key) {
    final index = options
        .where((el) => el.connected)
        .toList()
        .indexWhere((el) => el.props['value'] == key);
    if (index < 0) return;
    final top = index * 30.0, bottom = top + 30;
    if (top < scrollTop) {
      scrollTop = top;
    } else if (bottom > scrollTop + 100) {
      scrollTop = bottom - 100;
    }
  }

  void focus(Object? target) {
    activeElement = target;
    if (target is Element && target.connected) {
      instance.parts.option.resolve(target.props).focused();
    }
  }

  /// Sends a key to what has focus, and returns whether it was prevented.
  bool press(String key, {bool meta = false}) => switch (activeElement) {
    input => instance.parts.input.resolve(null).keydown(key, meta: meta),
    final Element el =>
      instance.parts.option.resolve(el.props).keydown(key, meta: meta),
    _ => false,
  };

  void type(String query) => instance.api.search(query);
  String? highlighted() => instance.context.state.highlighted;
  List<String> shown() => [
    for (final el in options)
      if (el.connected) el.text,
  ];

  void cleanup() {
    for (final cleanup in cleanups.reversed) {
      cleanup();
    }
    instance.dispose();
  }
}

final fruits = <Map<String, Object?>>[
  {'value': 'apple', 'label': 'Apple'},
  {'value': 'banana', 'label': 'Banana'},
  {'value': 'cherry', 'label': 'Cherry', 'disabled': true},
  {'value': 'date', 'label': 'Date'},
];

// `deferred` mounts and unmounts options in a microtask after a change, the
// way frameworks that batch their renders do.
Rendered render(
  PickerOptions options,
  List<Map<String, Object?>> values, {
  bool deferred = false,
}) {
  final instance = picker.create(options);
  final rendered = Rendered(instance, [
    for (final props in values) Element(props),
  ]);
  addTearDown(rendered.cleanup);
  final listbox = instance.api.listbox;
  // The DOM orders the registered options.
  listbox.bindOrder(
    () => [
      for (final el in rendered.options)
        if (el.connected) el.props['value'] as String,
    ],
  );
  listbox.bindFocus(
    option: (key) {
      final el = rendered.options
          .where((el) => el.connected && el.props['value'] == key)
          .firstOrNull;
      if (el != null && !identical(rendered.activeElement, el)) {
        rendered.focus(el);
      }
    },
    // Focus that fell to the page returns to the list.
    list: () => rendered.activeElement ??= list,
  );
  listbox.bindReveal(rendered.reveal);
  for (final el in rendered.options) {
    void sync() {
      if (!instance.context.mounted) return;
      final view = instance.parts.option.resolve(el.props);
      if (view.present && !el.connected) {
        el.connected = true;
        el.part = instance.mountPart('option')
          ..update(const {}, el.props, const {});
      } else if (!view.present && el.connected) {
        el.part?.dispose();
        el.part = null;
        el.connected = false;
        if (identical(rendered.activeElement, el)) {
          rendered.activeElement = null;
        }
      }
      el.attrs = instance.parts.option.resolve(el.props).attrs;
    }

    sync();
    void listener() => deferred ? scheduleMicrotask(sync) : sync();
    instance.context.addListener(listener);
    rendered.cleanups.add(() => instance.context.removeListener(listener));
  }
  void syncInput() =>
      rendered.inputAttrs = instance.parts.input.resolve(null).attrs;
  syncInput();
  instance.context.addListener(syncInput);
  rendered.cleanups.add(() => instance.context.removeListener(syncInput));
  return rendered;
}

List<String> describe(List<ListEntry<String>> data) => [
  for (final entry in data)
    switch (entry) {
      ListItem(:final key) => key,
      ListSeparator() => '|',
      ListGroup(:final label, :final items) =>
        '$label(${items.map((i) => i.key).join(',')})',
    },
];

void main() {
  group('createListbox', () {
    test(
      'options render their attributes on the server, before anything binds',
      () {
        final instance = picker.create(const PickerOptions());
        addTearDown(instance.dispose);
        final attrs = instance.parts.option.resolve({
          'value': 'apple',
          'disabled': true,
        }).attrs;
        expect(attrs, containsPair('id', 'p-option-apple'));
        expect(attrs, containsPair('role', 'option'));
        expect(attrs, containsPair('tabindex', '-1'));
        expect(attrs, containsPair('aria-disabled', 'true'));
        expect(
          instance.parts.input.resolve(null).attrs['aria-activedescendant'],
          isNull,
        );
      },
    );

    test(
      'with virtual focus, the arrows move the highlight and focus stays in the input',
      () async {
        final r = render(
          const PickerOptions(focus: ListboxFocus.virtual),
          fruits,
        );
        await tick();
        r.focus(input);
        r.press('ArrowDown');
        expect(r.highlighted(), 'apple');
        expect(r.inputAttrs['aria-activedescendant'], 'p-option-apple');
        expect(r.options[0].hasAttribute('data-highlighted'), isTrue);
        expect(r.options[0].hasAttribute('tabindex'), isFalse);
        r.press('ArrowDown');
        r.press('ArrowDown');
        expect(r.highlighted(), 'date');
        expect(r.activeElement, input);
        r.press('ArrowUp');
        expect(r.highlighted(), 'banana');
        expect(r.press('Home'), isFalse);
        r.press('Enter');
        expect(r.options[1].attrs['aria-selected'], 'true');
      },
    );

    test('moving past either end wraps, or stops without loop', () async {
      final wraps = render(
        const PickerOptions(focus: ListboxFocus.virtual),
        fruits,
      );
      await tick();
      wraps.focus(input);
      wraps.press('ArrowUp');
      expect(wraps.highlighted(), 'date');
      wraps.press('ArrowDown');
      expect(wraps.highlighted(), 'apple');
      final stops = render(
        const PickerOptions(focus: ListboxFocus.virtual, loop: false),
        fruits,
      );
      await tick();
      stops.focus(input);
      stops.press('ArrowUp');
      stops.press('ArrowDown');
      expect(stops.highlighted(), 'date');
    });

    test(
      'typing filters the bound options, and the highlight leaves with its option',
      () async {
        final r = render(
          const PickerOptions(focus: ListboxFocus.virtual),
          fruits,
        );
        await tick();
        r.focus(input);
        r.press('ArrowDown');
        expect(r.highlighted(), 'apple');
        r.type('an');
        await tick();
        expect(r.shown(), ['Banana']);
        expect(r.highlighted(), isNull);
        expect(r.instance.api.listbox.count(), 1);
        r.press('ArrowDown');
        expect(r.highlighted(), 'banana');
        r.type('');
        await tick();
        expect(r.shown(), ['Apple', 'Banana', 'Cherry', 'Date']);
      },
    );

    test(
      'with real focus, the keys move focus, and Home, End and typing find options',
      () async {
        final r = render(const PickerOptions(), fruits);
        await tick();
        r.focus(r.options[0]);
        r.press('ArrowDown');
        expect(r.activeElement, r.options[1]);
        r.press('End');
        expect(r.activeElement, r.options[3]);
        r.press('Home');
        expect(r.highlighted(), 'apple');
        r.press('d');
        expect(r.activeElement, r.options[3]);
        expect(r.press(' '), isFalse);
      },
    );

    test(
      'data items render filtered, and a function filter ranks them',
      () async {
        final items = <ListEntry<String>>[
          const ListItem('Apple', 'Apple'),
          const ListSeparator(),
          const ListGroup('Berries', [
            ListItem('Blueberry', 'Blueberry'),
            ListItem('Raspberry', 'Raspberry'),
          ]),
        ];
        final instance = picker.create(
          PickerOptions(
            items: items,
            filter: ListFilter.score((item, query) {
              final label = item.label.toLowerCase();
              return label.startsWith(query)
                  ? 2
                  : label.contains(query)
                  ? 1
                  : 0;
            }),
          ),
        );
        addTearDown(instance.dispose);
        final api = instance.api;
        expect(api.listbox.items(), same(items));
        api.search('r');
        expect(describe(api.listbox.items()), ['Berries(Raspberry,Blueberry)']);
        expect(api.listbox.count(), 2);
      },
    );

    test(
      'the highlight reports its index, and reaching the last option asks for the next page',
      () async {
        var ends = 0;
        final highlights = <(String?, int)>[];
        final r = render(
          PickerOptions(
            focus: ListboxFocus.virtual,
            onEnd: () => ends++,
            onHighlight: (key, details) => highlights.add((key, details.index)),
          ),
          fruits,
        );
        await tick();
        r.focus(input);
        r.press('ArrowDown');
        expect(highlights.last, ('apple', 0));
        expect(ends, 0);
        r.press('ArrowDown', meta: true);
        expect(highlights.last, ('date', 3));
        expect(ends, 1);
      },
    );

    test(
      'the highlighted option leaving the list reports no highlight',
      () async {
        final highlights = <(String?, int)>[];
        final r = render(
          PickerOptions(
            focus: ListboxFocus.virtual,
            onHighlight: (key, details) => highlights.add((key, details.index)),
          ),
          fruits,
        );
        await tick();
        r.focus(input);
        r.press('ArrowDown');
        expect(highlights.last, ('apple', 0));
        r.type('ban');
        await tick();
        expect(r.highlighted(), isNull);
        expect(highlights.last, (null, -1));
      },
    );

    test(
      'with real focus, focus that lands on an option another way highlights it',
      () async {
        final r = render(const PickerOptions(), fruits);
        await tick();
        r.focus(r.options[1]);
        expect(r.highlighted(), 'banana');
        expect(r.activeElement, r.options[1]);
      },
    );

    test(
      "an empty list highlights nothing, so Enter can't choose a hidden option",
      () async {
        final instance = picker.create(
          const PickerOptions(
            focus: ListboxFocus.virtual,
            items: [ListItem('Apple', 'Apple'), ListItem('Banana', 'Banana')],
          ),
        );
        addTearDown(instance.dispose);
        final api = instance.api;
        api.listbox.moveTo(ListboxEdge.first);
        expect(instance.context.state.highlighted, 'Apple');
        api.search('zz');
        api.listbox.moveTo(ListboxEdge.first);
        expect(instance.context.state.highlighted, isNull);
        expect(api.listbox.activeId(instance.context.state), isNull);
      },
    );

    test(
      'the first match stays highlighted while options mount after the query changes',
      () async {
        final r = render(
          const PickerOptions(focus: ListboxFocus.virtual),
          fruits,
          deferred: true,
        );
        await tick();
        r.focus(input);
        r.type('an');
        await tick();
        r.type('');
        r.instance.api.listbox.moveTo(ListboxEdge.first);
        expect(r.highlighted(), 'banana');
        await tick();
        expect(r.highlighted(), 'apple');
        r.press('ArrowDown');
        await tick();
        expect(r.highlighted(), 'banana');
      },
    );

    test(
      'with real focus, focus returns to the list when its option leaves',
      () async {
        final r = render(const PickerOptions(), fruits);
        await tick();
        r.focus(r.options[3]);
        r.type('an');
        await tick();
        expect(r.activeElement, list);
      },
    );

    test('deferred focus restoration stops when the list unmounts', () async {
      final r = render(const PickerOptions(), fruits);
      await tick();
      r.focus(r.options[3]);
      r.type('an');
      r.instance.dispose();
      final active = r.activeElement;
      await tick();
      expect(r.activeElement, same(active));
    });

    // Ported from upstream (#1946).
    final trees = [
      for (final value in ['ash', 'birch', 'cedar', 'elm', 'fir'])
        <String, Object?>{'value': value},
    ];

    test("a pointer highlight leaves the list where it's scrolled", () async {
      final r = render(const PickerOptions(focus: ListboxFocus.virtual), trees);
      await tick();
      r.instance.parts.option.resolve(r.options[3].props).pointermove();
      expect(r.highlighted(), 'elm');
      expect(r.scrollTop, 0);
    });

    test(
      'the keys and typing scroll the highlighted option into view',
      () async {
        final r = render(const PickerOptions(), trees);
        await tick();
        r.focus(r.options[0]);
        r.press('End');
        expect(r.scrollTop, 50);
        r.press('Home');
        expect(r.scrollTop, 0);
        r.press('e');
        expect(r.activeElement, r.options[3]);
        expect(r.scrollTop, 20);
      },
    );
  });
}
