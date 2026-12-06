@TestOn('browser')
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/src/announce.dart' show listenToAnnouncements;
import 'package:ui_sdk_jaspr/src/dom_tree.dart'
    show pageLocale, toLocale, userLocale;
import 'package:ui_sdk_jaspr/src/text_value_writes.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

@JS('Object.getOwnPropertyDescriptor')
external JSObject? _descriptor(JSObject target, String property);
@JS('Object.defineProperty')
external void _define(JSObject target, String property, JSObject descriptor);
@JS('Reflect.deleteProperty')
external bool _delete(JSObject target, String property);
@JS('HTMLInputElement.prototype')
external JSObject get _inputPrototype;

// A layer that wraps an element's `value` once, as a testing library does.
void wrapOnce(web.HTMLInputElement el, List<String> seen) {
  final inner =
      _descriptor(el, 'value') ?? _descriptor(_inputPrototype, 'value')!;
  final read = inner['get'] as JSFunction, write = inner['set'] as JSFunction;
  final descriptor = JSObject()
    ..['configurable'] = true.toJS
    ..['get'] = ((JSObject self) => read.callAsFunction(self)).toJSCaptureThis
    ..['set'] = ((JSObject self, JSString value) {
      seen.add(value.toDart);
      write.callAsFunction(self, value);
    }).toJSCaptureThis;
  _define(el, 'value', descriptor);
}

final _settle = () => Future<void>.delayed(const Duration(milliseconds: 10));

/// Rebuilds its child from [build] whenever [rebuild] runs.
class _Harness extends StatefulComponent {
  const _Harness(this.build);
  final Component Function() build;
  @override
  State<_Harness> createState() => _HarnessState();
}

void Function() _rebuild = () {};

class _HarnessState extends State<_Harness> {
  @override
  void initState() {
    super.initState();
    _rebuild = () => setState(() {});
  }

  @override
  Component build(BuildContext context) => component.build();
}

void main() {
  group('locale tags', () {
    test('keeps a tag Intl accepts, canonicalized', () {
      expect(toLocale('en-US'), 'en-US');
      expect(toLocale('de'), 'de');
      expect(toLocale('EN-us'), 'en-US');
    });

    test('gives undefined for a tag Intl rejects, or none', () {
      expect(toLocale('not a locale!'), isNull);
      expect(toLocale(''), isNull);
      expect(toLocale(null), isNull);
    });

    test("falls back to the user's language when the page's is unusable", () {
      final html = web.document.documentElement!;
      final navigator = web.window.navigator as JSObject;
      html.setAttribute('lang', '??');
      _define(
        navigator,
        'languages',
        JSObject()
          ..['configurable'] = true.toJS
          ..['get'] = (() => ['fr_FR'.toJS].toJS).toJS,
      );
      try {
        expect(pageLocale(web.document.body!), 'fr-FR');
        expect(userLocale(), 'fr-FR');
      } finally {
        _delete(navigator, 'languages');
        html.removeAttribute('lang');
      }
    });
  });

  group('value wrappers', () {
    test('a value wrapper added after binding stays through unbinding and binding again', () {
      final el = web.document.createElement('input') as web.HTMLInputElement;
      final seen = <String>[], heard = <String>[];
      final stop = watchTextWrites(el, () {});
      wrapOnce(el, seen);
      stop();
      watchTextWrites(el, () => heard.add('write'));
      el.value = 'x';
      expect(seen, ['x']);
      expect(heard, ['write']);
      expect(el.value, 'x');
    });

    test('binding again wraps anew once a later layer took its wrapper off with ours', () {
      final el = web.document.createElement('input') as web.HTMLInputElement;
      final heard = <String>[];
      final stop = watchTextWrites(el, () {});
      wrapOnce(el, []);
      stop();
      _delete(el, 'value');
      watchTextWrites(el, () => heard.add('write'));
      el.value = 'x';
      expect(heard, ['write']);
    });

    test(
      "unbinding with nothing wrapped after puts the element's own value back",
      () {
        final el = web.document.createElement('input') as web.HTMLInputElement;
        watchTextWrites(el, () {})();
        expect(_descriptor(el, 'value'), isNull);
      },
    );
  });

  group('component validity', () {
    web.HTMLInputElement input() =>
        web.document.createElement('input') as web.HTMLInputElement;

    test("a component's message blocks the input until it clears it", () {
      final el = input();
      setComponentValidity(el, 'Enter a valid date.');
      expect(el.validity.customError, true);
      expect(el.validationMessage, 'Enter a valid date.');
      setComponentValidity(el, '');
      expect(el.validity.valid, true);
    });

    test('clearing puts back the message the app had set', () {
      final el = input();
      el.setCustomValidity('Taken by the server.');
      setComponentValidity(el, 'Enter a valid date.');
      expect(el.validationMessage, 'Enter a valid date.');
      setComponentValidity(el, '');
      expect(el.validationMessage, 'Taken by the server.');
    });

    test('a message the app sets while the component holds one stays when the component clears', () {
      final el = input();
      setComponentValidity(el, 'Enter a valid date.');
      el.setCustomValidity('Taken by the server.');
      setComponentValidity(el, '');
      expect(el.validationMessage, 'Taken by the server.');
    });

    test(
      'fields hear each change, and nothing when the message stays the same',
      () {
        final el = input();
        final heard = <web.HTMLElement>[];
        final stop = onValidityChange(heard.add);
        addTearDown(stop);
        setComponentValidity(el, 'Enter a valid date.');
        setComponentValidity(el, 'Enter a valid date.');
        setComponentValidity(el, '');
        setComponentValidity(el, '');
        expect(heard, [el, el]);
      },
    );

    test(
      'clearing while the input is disabled leaves it valid once enabled',
      () {
        final el = input();
        setComponentValidity(el, 'Enter a valid date.');
        el.disabled = true;
        setComponentValidity(el, '');
        el.disabled = false;
        expect(el.validity.valid, true);
      },
    );

    test('a message the app had set comes back when the component clears while disabled', () {
      final el = input();
      el.setCustomValidity('Taken by the server.');
      setComponentValidity(el, 'Enter a valid date.');
      el.disabled = true;
      setComponentValidity(el, '');
      el.disabled = false;
      expect(el.validationMessage, 'Taken by the server.');
    });
  });

  group('on a Spanish page', () {
    const items = [
      SelectOption('apple', 'Apple'),
      SelectOption('banana', 'Banana'),
      SelectOption('orange', 'Orange'),
    ];
    String more(int count) => '$count más';
    setUp(() => web.document.documentElement!.setAttribute('lang', 'es'));
    tearDown(() => web.document.documentElement!.removeAttribute('lang'));

    testClient(
      "a Select's value joins its labels like the server's until the trigger binds, then in Spanish",
      (tester) async {
        final c = SelectController(
          items,
          multiple: true,
          initialValues: ['apple', 'banana', 'orange'],
        );
        tester.pumpComponent(
          SdkSelect(
            id: 'fruit',
            label: 'Fruit',
            placeholder: 'Choose',
            controller: c,
            maxLabels: 1,
            getMoreLabel: more,
          ),
        );
        String text() =>
            web.document.getElementById('fruit-trigger')?.textContent ?? '';
        expect(text(), contains('Apple and 2 más'));
        await pumpEventQueue();
        expect(text(), contains('Apple y 2 más'));
      },
    );

    testClient(
      "a Combobox's value joins its labels like the server's until the input binds, then in Spanish",
      (tester) async {
        final c = ComboboxController(
          items,
          multiple: true,
          initial: ['apple', 'banana', 'orange'],
        );
        tester.pumpComponent(
          SdkCombobox(
            id: 'fruit',
            label: 'Fruit',
            controller: c,
            maxLabels: 1,
            getMoreLabel: more,
            valueBuilder: (value) => span(id: 'summary', [.text(value.label)]),
          ),
        );
        String? summary() =>
            web.document.getElementById('summary')?.textContent;
        expect(summary(), 'Apple and 2 más');
        await pumpEventQueue();
        expect(summary(), 'Apple y 2 más');
      },
    );

    testClient(
      'a Combobox whose input is in its popup joins them in Spanish once its trigger binds',
      (tester) async {
        final c = ComboboxController(
          items,
          multiple: true,
          initial: ['apple', 'banana', 'orange'],
        );
        tester.pumpComponent(
          SdkCombobox(
            id: 'fruit',
            label: 'Fruit',
            controller: c,
            inputInPopup: true,
            maxLabels: 1,
            getMoreLabel: more,
          ),
        );
        await pumpEventQueue();
        expect(
          web.document.getElementById('fruit-trigger')?.textContent,
          contains('Apple y 2 más'),
        );
      },
    );
  });

  testClient(
    "an error that appears or changes later is announced, one from the first render or a submit isn't",
    (tester) async {
      final heard = <String>[];
      final stop = listenToAnnouncements(heard.add);
      addTearDown(stop);
      bool? invalid = true;
      String? error = 'Enter your email.';
      tester.pumpComponent(
        form(id: 'form', [
          _Harness(
            () => SdkField(
              id: 'email',
              label: 'Email',
              required: true,
              invalid: invalid,
              error: error,
              builder: (control) => control.input(InputController()),
            ),
          ),
        ]),
      );
      await pumpEventQueue();
      await _settle();
      expect(heard, isEmpty);

      error = 'Enter a valid email.';
      _rebuild();
      await pumpEventQueue();
      await _settle();
      expect(heard, ['Enter a valid email.']);

      invalid = null;
      error = null;
      _rebuild();
      await pumpEventQueue();
      await _settle();
      (web.document.getElementById('form') as web.HTMLFormElement)
          .requestSubmit();
      await pumpEventQueue();
      await _settle();
      expect(web.document.getElementById('email-error'), isNotNull);
      expect(heard, ['Enter a valid email.']);

      invalid = true;
      error = 'That email is taken.';
      _rebuild();
      await pumpEventQueue();
      await _settle();
      expect(heard, ['Enter a valid email.', 'That email is taken.']);
      _rebuild();
      await pumpEventQueue();
      await _settle();
      expect(heard, ['Enter a valid email.', 'That email is taken.']);
    },
  );

  // Upstream's field binding again (StrictMode, <Activity>) is a Jaspr field
  // leaving the page and coming back: a new mount, quiet like a first render.
  testClient(
    "an error that was showing stays quiet when the field shows again, a new one is announced",
    (tester) async {
      final heard = <String>[];
      final stop = listenToAnnouncements(heard.add);
      addTearDown(stop);
      var shown = true;
      var error = 'Enter a code.';
      tester.pumpComponent(
        _Harness(
          () => div([
            if (shown)
              SdkField(
                id: 'code',
                label: 'Code',
                invalid: true,
                error: error,
                builder: (control) => control.input(InputController()),
              ),
          ]),
        ),
      );
      await pumpEventQueue();
      await _settle();
      shown = false;
      _rebuild();
      await pumpEventQueue();
      shown = true;
      _rebuild();
      await pumpEventQueue();
      await _settle();
      expect(web.document.getElementById('code-error'), isNotNull);
      expect(heard, isEmpty);

      error = 'That code has expired.';
      _rebuild();
      await pumpEventQueue();
      await _settle();
      expect(heard, ['That code has expired.']);
    },
  );

  group('field control name', () {
    Future<web.HTMLInputElement> mountField(
      ClientTester tester,
      String Function() name,
    ) async {
      tester.pumpComponent(
        _Harness(
          () => SdkPrimitive(
            definition: fieldPrimitive,
            options: SdkFieldOptions(id: 'f', name: name()),
            builder: (instance) => SdkDomPart(
              slot: 'root',
              tag: 'div',
              id: 'root',
              children: [
                label([.text('Email')]),
                input(id: 'first'),
              ],
            ),
          ),
        ),
      );
      await pumpEventQueue();
      return web.document.querySelector('#root input') as web.HTMLInputElement;
    }

    web.HTMLInputElement replaceControl(
      web.HTMLInputElement old, [
      String? name,
    ]) {
      final next = web.document.createElement('input') as web.HTMLInputElement;
      if (name != null) next.name = name;
      old.replaceWith(next);
      return next;
    }

    testClient(
      'a new control that names itself what the field named the old one keeps its own name',
      (tester) async {
        var name = 'email';
        final first = await mountField(tester, () => name);
        expect(first.name, 'email');
        final next = replaceControl(first, 'email');
        await pumpEventQueue();
        name = 'contact';
        _rebuild();
        await pumpEventQueue();
        expect(next.name, 'email');
      },
    );

    testClient('a new control without a name takes the field\'s', (
      tester,
    ) async {
      var name = 'email';
      final first = await mountField(tester, () => name);
      expect(first.name, 'email');
      final next = replaceControl(first);
      await pumpEventQueue();
      name = 'contact';
      _rebuild();
      await pumpEventQueue();
      expect(next.name, 'contact');
    });
  });
}
