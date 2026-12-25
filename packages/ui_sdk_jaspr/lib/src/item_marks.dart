import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

import 'observation_names.dart' show agentChoiceConfirm, agentInnerConfirms;
import 'primitive.dart' show SdkObservationScope;

/// What the page shows for one item: its [element] on the page, else what the
/// app builds for it, or null when the app builds nothing of its own.
typedef ItemMarkup = ({web.Element? element, Component? Function() build});

/// Reads the `data-agent-confirm` in the markup of the items an agent's step
/// changes. An item that isn't on the page, like an option of a closed list,
/// is built a moment in a hidden copy, so nothing opens, scrolls or takes
/// focus for it.
class ItemMarks {
  _ItemCopiesState? _view;
  Future<void>? _reading;

  /// Renders the hidden copies. Place it inside the component.
  late final Component copies = _ItemCopies(this);

  /// Reads the marks on [markup], by the value of the item that needs them.
  /// [region] is the mark around the whole component.
  Future<AgentItemMarks> read(
    Map<String, Iterable<ItemMarkup>> markup, {
    required String? region,
  }) async {
    // Two reads can't share the copies.
    while (_reading != null) {
      await _reading;
    }
    final items = <AgentItem>[], unread = <String>{};
    final copied = <({String value, Component child})>[];
    for (final MapEntry(key: value, value: parts) in markup.entries) {
      for (final part in parts) {
        if (part.element case final element? when element.isConnected) {
          items.add(
            AgentItem(value, '', confirm: agentChoiceConfirm(element, region)),
          );
        } else if (part.build() case final child?) {
          copied.add((value: value, child: child));
        }
      }
    }
    if (copied.isEmpty) return (items: items, unread: unread);
    final done = Completer<void>();
    _reading = done.future;
    try {
      final nodes = await _view?.show([for (final copy in copied) copy.child]);
      for (final (index, copy) in copied.indexed) {
        final node = nodes?.elementAtOrNull(index);
        if (node == null) {
          unread.add(copy.value);
          continue;
        }
        for (final mark in agentInnerConfirms(node)) {
          items.add(AgentItem(copy.value, '', confirm: mark));
        }
      }
    } finally {
      _view?.clear();
      _reading = null;
      done.complete();
    }
    return (items: items, unread: unread);
  }
}

class _ItemCopies extends StatefulComponent {
  const _ItemCopies(this.marks);
  final ItemMarks marks;
  @override
  State<_ItemCopies> createState() => _ItemCopiesState();
}

class _ItemCopiesState extends State<_ItemCopies> {
  // An app's own controls in a copy aren't components an agent can find.
  final apart = ObservationRegistry();
  final root = GlobalNodeKey<web.HTMLElement>();
  List<Component> shown = const [];
  Completer<void>? rendered;

  Future<List<web.Element>?> show(List<Component> children) async {
    if (!mounted) return null;
    final frame = rendered = Completer<void>();
    setState(() => shown = children);
    await frame.future;
    final copies = root.currentNode?.children;
    if (!mounted || copies == null) return null;
    return [for (var i = 0; i < copies.length; i++) copies.item(i)!];
  }

  void clear() {
    if (mounted && shown.isNotEmpty) setState(() => shown = const []);
  }

  void settle() {
    if (rendered case final frame? when !frame.isCompleted) frame.complete();
  }

  @override
  void initState() {
    super.initState();
    component.marks._view = this;
  }

  @override
  void didUpdateComponent(_ItemCopies old) {
    super.didUpdateComponent(old);
    if (old.marks == component.marks) return;
    if (old.marks._view == this) old.marks._view = null;
    component.marks._view = this;
  }

  @override
  void dispose() {
    if (component.marks._view == this) component.marks._view = null;
    settle();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    if (shown.isEmpty) return const Component.fragment([]);
    context.binding.addPostFrameCallback(settle);
    return SdkObservationScope(
      registry: apart,
      child: div(
        key: root,
        attributes: const {
          'hidden': '',
          'inert': '',
          'aria-hidden': 'true',
          'style': 'display:none!important',
        },
        [
          for (final (index, child) in shown.indexed)
            div(key: ValueKey(index), [child]),
        ],
      ),
    );
  }
}
