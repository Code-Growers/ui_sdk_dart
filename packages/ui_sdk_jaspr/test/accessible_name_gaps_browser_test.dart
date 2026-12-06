@TestOn('browser')
library;

// Ports of upstream accessible-name.test.ts. Each name is read twice: by the
// testing kit's `accessibleName`, and by `nativeAccessibleName`, which names
// the controls an agent sees.
import 'package:test/test.dart';
import 'package:ui_sdk_jaspr/src/observation_names.dart';
import 'package:ui_sdk_jaspr/src/testing/aria.dart';
import 'package:universal_web/js_interop.dart';
import 'dart:js_interop_unsafe';
import 'package:universal_web/web.dart' as web;

// The names of the element with id "target" in `markup`, the kit's and the agent's.
List<String> namesIn(String markup) {
  web.document.body!.innerHTML = markup.toJS;
  final target = web.document.getElementById('target')! as web.HTMLElement;
  return [accessibleName(target), nativeAccessibleName(target)];
}

Matcher both(String name) => equals([name, name]);

void main() {
  tearDown(() => web.document.body!.innerHTML = ''.toJS);

  test('an input with only a title is named by it', () {
    expect(namesIn('<input id="target" title="Volume">'), both('Volume'));
  });

  test("an input's labels join in order", () {
    expect(
      namesIn(
        '<label for="target">Start</label><label for="target">date</label><input id="target">',
      ),
      both('Start date'),
    );
  });

  test('aria-labelledby text collapses its whitespace', () {
    expect(
      namesIn(
        '<span id="font">Font   size</span><div id="target" aria-labelledby="font"></div>',
      ),
      both('Font size'),
    );
  });

  test("an element's content leaves out what's hidden inside it", () {
    expect(
      namesIn(
        '<button id="target" role="checkbox"><span hidden>Hidden only</span></button>',
      ),
      both(''),
    );
    expect(
      namesIn('''<button id="target">
      Save
      <span aria-hidden="true">⌘S</span>
      <span style="display: none">draft</span>
      <span style="visibility: hidden">copy</span>
    </button>'''),
      both('Save'),
    );
  });

  test('a hidden element aria-labelledby points at still names it', () {
    expect(
      namesIn('''<span id="label" hidden>Explicit label</span>
      <button id="target" role="checkbox" aria-labelledby="label"></button>'''),
      both('Explicit label'),
    );
  });

  test("an icon button is named by its image's alt or its icon's label or title", () {
    expect(
      namesIn('<button id="target"><img alt="Close"></button>'),
      both('Close'),
    );
    expect(
      namesIn(
        '<button id="target"><svg role="img" aria-label="Settings"></svg></button>',
      ),
      both('Settings'),
    );
    expect(
      namesIn(
        '<button id="target"><svg><title>Search</title><path /></svg></button>',
      ),
      both('Search'),
    );
    expect(
      namesIn(
        '<button id="target"><svg aria-hidden="true"><title>Search</title></svg>Find</button>',
      ),
      both('Find'),
    );
  });

  test("an element inside another's content adds its own label", () {
    expect(
      namesIn(
        '<button id="target"><span aria-label="Delete"></span> row</button>',
      ),
      both('Delete row'),
    );
    expect(
      namesIn(
        '<span id="what">Archive</span><button id="target"><span aria-labelledby="what"></span></button>',
      ),
      both('Archive'),
    );
  });

  test("a field inside its label doesn't repeat in its name", () {
    expect(
      namesIn('<label>Volume <input id="target" title="Level"></label>'),
      both('Volume'),
    );
  });

  test('a button only its label names has a name', () {
    expect(
      namesIn('<label for="target">Save</label><button id="target"></button>'),
      both('Save'),
    );
  });

  test("children that aren't plain inline read as separate words, inline ones run together", () {
    expect(
      namesIn(
        '<button id="target" style="display: flex"><span style="display: block">Read</span><span style="display: block">Swedish orders</span></button>',
      ),
      both('Read Swedish orders'),
    );
    expect(
      namesIn(
        '<button id="target"><span style="display: inline-block">Read</span><span style="display: inline-block">Swedish</span></button>',
      ),
      both('Read Swedish'),
    );
    expect(namesIn('<button id="target"><b>Hel</b>lo</button>'), both('Hello'));
    expect(
      namesIn(
        '<button id="target">Hel<span style="display: inline-block"></span>lo</button>',
      ),
      both('Hello'),
    );
    expect(
      namesIn(
        '<button id="target">Hel<span style="display: block"></span>lo</button>',
      ),
      both('Hel lo'),
    );
  });

  test('a label of plain text names without reading styles', () {
    web.document.body!.innerHTML =
        '<span id="label">Category</span><div id="target" role="listbox" aria-labelledby="label"></div>'
            .toJS;
    final window = web.window as JSObject;
    final original = window.getProperty<JSFunction>('getComputedStyle'.toJS);
    var reads = 0;
    JSAny? counted(JSAny element, [JSAny? pseudo]) {
      reads++;
      return original.callAsFunction(window, element, pseudo);
    }

    window.setProperty('getComputedStyle'.toJS, counted.toJS);
    try {
      final target = web.document.getElementById('target')! as web.HTMLElement;
      expect(accessibleName(target), 'Category');
      expect(nativeAccessibleName(target), 'Category');
      expect(reads, 0);
    } finally {
      window.setProperty('getComputedStyle'.toJS, original);
    }
  });

  test('a hidden label still gives all its text', () {
    expect(
      namesIn(
        '<span id="label" hidden>Pick <span hidden>a</span> fruit</span><div id="target" role="listbox" aria-labelledby="label"></div>',
      ),
      both('Pick a fruit'),
    );
  });

  test('text the page marks private stays out of the agent\'s names', () {
    expect(
      namesIn(
        '<button id="target">Pay <span data-agent-secret>4111</span></button>',
      ).last,
      'Pay',
    );
    expect(
      namesIn(
        '<span id="who" data-agent-hidden>Pat</span><div id="target" aria-labelledby="who" title="Row"></div>',
      ).last,
      'Row',
    );
  });
}
