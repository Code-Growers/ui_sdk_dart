// A component mounted in the page on its own, for tests: the test drives it
// with a person's input and reads what changed and what was announced.
import 'dart:async';

import 'package:jaspr/client.dart' show ClientAppBinding;
import 'package:jaspr/jaspr.dart' show Component;
import 'package:ui_sdk_core/ui_sdk_core.dart'
    show ObservationRegistry, ObservedChange;
import 'package:universal_web/web.dart' as web;

import '../announce.dart' show listenToAnnouncements;
import '../primitive.dart' show SdkObservationScope;
import 'input.dart' as input;

int _mounts = 0;
MountedView? _current;

/// A component [mountView] put in the page, with what a test reaches on it.
class MountedView {
  MountedView._(this.container, this.registry);

  /// The element the component renders into, last in the page's body.
  final web.HTMLElement container;

  /// The registry the component's controls report to.
  final ObservationRegistry registry;

  /// Every change that went through, step by step, with its reason and source.
  final changes = <ObservedChange>[];

  /// Changes as `observe` reports them: one per interaction a commit settles.
  final settled = <ObservedChange>[];

  /// What screen readers would be told, in order.
  final announced = <String>[];

  final _cleanups = <void Function()>[];

  /// The first element the component rendered, or the container while it
  /// rendered none.
  web.HTMLElement get root =>
      (container.firstElementChild as web.HTMLElement?) ?? container;

  /// The first element in the component that matches [selector].
  web.HTMLElement? find(String selector) =>
      container.querySelector(selector) as web.HTMLElement?;

  /// Presses keys one after another on the focused element, like `'Tab'`,
  /// `'Shift+Tab'` or `'Space'`. Tab from elsewhere in the page goes into
  /// the component.
  Future<void> keys(List<String> names) =>
      input.pressKeys(web.document, names, scope: container);

  /// Clicks an element with a mouse.
  Future<void> click(web.Element el) => input.clickElement(el);

  /// Drags an element with a mouse onto another, or by a distance.
  Future<void> drag(web.Element el, {web.Element? to, ({int x, int y})? by}) =>
      input.dragElement(el, to: to, by: by);

  /// Waits for what the component scheduled: microtasks, a timer and two frames.
  Future<void> settle() => input.settle();

  bool get mounted => _cleanups.isNotEmpty;

  /// Unmounts the component, stops listening and removes the container. A
  /// step that throws doesn't stop the rest; the first error is thrown after
  /// them all. Unmounting again does nothing.
  void unmount() {
    if (identical(_current, this)) _current = null;
    Object? first;
    StackTrace? stack;
    for (final step in _cleanups.reversed.toList()) {
      try {
        step();
      } catch (error, trace) {
        first ??= error;
        stack ??= trace;
      }
    }
    _cleanups.clear();
    if (first != null) Error.throwWithStackTrace(first, stack!);
  }
}

/// Renders [component] into a container of its own at the end of the page's
/// body, under an [SdkObservationScope] with [registry] or a new one, and
/// waits for it to settle. The view records the changes its controls report
/// and the announcements made while it's mounted.
///
/// The page has one root component, so one view is mounted at a time:
/// mounting another unmounts the one before. A mount that throws leaves
/// nothing in the page.
Future<MountedView> mountView(
  Component component, {
  ObservationRegistry? registry,
}) async {
  _current?.unmount();
  final id = 'ui-sdk-mount-${++_mounts}';
  final container = web.document.createElement('div') as web.HTMLElement
    ..id = id;
  final view = MountedView._(container, registry ?? ObservationRegistry());
  _current = view;
  view._cleanups.add(() => container.remove());
  try {
    web.document.body!.append(container);
    view._cleanups
      ..add(listenToAnnouncements(view.announced.add))
      ..add(view.registry.observe(view.changes.add, live: true))
      ..add(view.registry.observe(view.settled.add));
    final binding = ClientAppBinding.ensureInitialized();
    view._cleanups.add(binding.detachRootComponent);
    binding.attachRootComponent(
      SdkObservationScope(registry: view.registry, child: component),
      attachTo: '#$id',
    );
    await view.settle();
  } catch (_) {
    view.unmount();
    rethrow;
  }
  return view;
}
