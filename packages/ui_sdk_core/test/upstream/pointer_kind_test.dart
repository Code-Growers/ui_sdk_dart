// Ported from upstream packages/core/test/pointer-kind.test.ts.
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// A view of its own, since pointer kinds share queries per view, whose
/// media features match `matching`, which `change` can swap.
final class _Device implements MediaQueryView {
  _Device(List<String> matching) : current = matching.toSet();
  Set<String> current;
  final lists = <_Query>[];
  var added = 0;

  @override
  MediaQueryWatch matchMedia(String query) {
    final list = _Query(this, query);
    lists.add(list);
    return list;
  }

  void change(List<String> next) {
    current = next.toSet();
    for (final list in lists) {
      for (final listener in [...list.listeners]) {
        listener();
      }
    }
  }
}

final class _Query implements MediaQueryWatch {
  _Query(this.device, this.media);
  final _Device device;
  @override
  final String media;
  final listeners = <void Function()>[];

  @override
  bool get matches => device.current.contains(media);

  @override
  void Function() listen(void Function() onChange) {
    device.added++;
    listeners.add(onChange);
    return () => listeners.remove(onChange);
  }
}

const phone = [
  '(pointer: coarse)',
  '(hover: none)',
  '(any-pointer: coarse)',
  '(any-hover: none)',
];
const tabletWithTrackpad = [
  '(pointer: coarse)',
  '(hover: none)',
  '(any-pointer: fine)',
  '(any-pointer: coarse)',
  '(any-hover: hover)',
];

void main() {
  group('createPointerKind', () {
    test("starts unknown, or at the server's guess, then reads the device", () {
      final view = _Device(phone);
      final kind = PointerKind(view: view, initial: pointerKindOf('?1'));
      expect(kind.initialState, (
        pointer: PointerPrecision.coarse,
        hover: PointerHover.none,
        anyPointer: PointerPrecision.unknown,
        anyHover: PointerHover.unknown,
      ));
      expect(kind.get(), (
        pointer: PointerPrecision.coarse,
        hover: PointerHover.none,
        anyPointer: PointerPrecision.coarse,
        anyHover: PointerHover.none,
      ));
      expect(identical(kind.get(), kind.get()), isTrue);
      expect(PointerKind().initialState.pointer, PointerPrecision.unknown);
    });

    test('hears a trackpad attached to a tablet, sharing one set of listeners '
        'between kinds', () {
      final view = _Device(phone);
      final first = PointerKind(view: view);
      final second = PointerKind(view: view);
      final heard = <PointerKindState>[];
      final stop = first.subscribe(heard.add);
      second.subscribe((_) {});
      final listening = view.added;
      view.change(tabletWithTrackpad);
      expect(heard.last, (
        pointer: PointerPrecision.coarse,
        hover: PointerHover.none,
        anyPointer: PointerPrecision.fine,
        anyHover: PointerHover.hover,
      ));
      expect(view.added, listening);
      stop();
      heard.clear();
      view.change(phone);
      expect(heard, isEmpty);
    });

    test("reads unknown where the browser doesn't know the features", () {
      expect(PointerKind(view: _Device(const [])).get(), (
        pointer: PointerPrecision.unknown,
        hover: PointerHover.unknown,
        anyPointer: PointerPrecision.unknown,
        anyHover: PointerHover.unknown,
      ));
    });

    test("guesses from Sec-CH-UA-Mobile only when it's sent", () {
      expect(pointerKindOf('?0'), (
        pointer: PointerPrecision.fine,
        hover: PointerHover.hover,
      ));
      expect(pointerKindOf(null), (pointer: null, hover: null));
    });

    test('the last subscription to leave a view stops its listeners', () {
      final view = _Device(phone);
      final a = PointerKind(view: view).subscribe((_) {});
      final b = PointerKind(view: view).subscribe((_) {});
      a();
      expect(view.lists.every((q) => q.listeners.isNotEmpty), isTrue);
      b();
      expect(view.lists.every((q) => q.listeners.isEmpty), isTrue);
    });
  });
}
