import 'field.dart' show SdkFieldSet;
import 'separator.dart';
import 'primitive.dart' show PrimitiveScopeLookup, enclosingParts;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// A row of controls with one tab stop and arrow-key movement between them.
class SdkToolbar extends StatefulWidget {
  const SdkToolbar({
    super.key,
    required this.label,
    required this.controller,
    this.itemBuilder,
    this.child,
    this.onNavigate,
  });

  /// Compose independently mounted [SdkToolbarMember]s in a custom layout.
  final Widget? child;
  final String label;
  final ToolbarController controller;
  final Widget Function(ToolbarItem, bool focused)? itemBuilder;
  final ValueChanged<String>? onNavigate;
  @override
  State<SdkToolbar> createState() => _ToolbarState();
}

class _ToolbarState extends State<SdkToolbar> {
  ToolbarController get c => widget.controller;
  final nodes = <String, FocusNode>{},
      editors = <String, TextEditingController>{};
  int request = 0;
  ToolbarComposition? composition;
  bool scanPending = false;
  bool refreshPending = false;
  final joined = <String, VoidCallback>{};
  late final joint = _ComposedJoint(this);

  void scheduleScan() {
    if (scanPending || widget.child == null) return;
    scanPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      scanPending = false;
      if (!mounted || widget.child == null) return;
      final members = <ToolbarItem>[];
      final groupDisabled = <String>{};
      void visit(Element element, bool inGroup) {
        final part = element.widget;
        if (part is SdkToolbar || part is Offstage && part.offstage) return;
        final item = switch (part) {
          SdkToolbarMember() => part.item,
          JoinedToolbarMember() when identical(part.toolbar, joint) =>
            part.item,
          _ => null,
        };
        if (item != null) {
          members.add(item);
          if (inGroup) groupDisabled.add(item.value);
          return;
        }
        final disabled = inGroup || part is SdkToolbarGroup && part.disabled;
        element.visitChildElements((next) => visit(next, disabled));
      }

      context.visitChildElements((child) => visit(child, false));
      (composition ??= ToolbarComposition(
        c,
      )).sync(members, groupDisabled: groupDisabled);
      // A keyed subtree can move without rebuilding its members. Check after
      // the next scheduled frame, without requesting a frame while idle.
      scheduleScan();
    });
  }

  void attach() {
    request = c.focusRequest;
    syncItems();
    c.addListener(refresh);
    release = c.bindFormDisabled(
      () => mounted && SdkFieldSet.disabledOf(context),
    );
  }

  late VoidCallback release;

  void syncItems() {
    final ids = <String>{}, inputs = <String>{};
    for (final item in c.items) {
      final id = item.value;
      // A joined control owns its focus node.
      if (joined.containsKey(id)) continue;
      ids.add(id);
      final node = nodes.putIfAbsent(
        id,
        () => FocusNode(debugLabel: item.label),
      );
      node.canRequestFocus = c.focusable(id);
      node.skipTraversal = (composition?.tabStop ?? c.active) != id;
      if (item.kind == ToolbarKind.input) {
        inputs.add(id);
        final editor = editors.putIfAbsent(
          id,
          () => TextEditingController(text: c.text(id)),
        );
        if (editor.text != c.text(id)) editor.text = c.text(id);
      }
    }
    for (final id in nodes.keys.toSet().difference(ids)) {
      nodes.remove(id)!.dispose();
    }
    for (final id in editors.keys.toSet().difference(inputs)) {
      editors.remove(id)!.dispose();
    }
  }

  void refresh() {
    // A sibling may release its members while Flutter finalizes the tree.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      if (!refreshPending) {
        refreshPending = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          refreshPending = false;
          if (mounted) refresh();
        });
      }
      return;
    }
    syncItems();
    if (request != c.focusRequest) {
      request = c.focusRequest;
      if (c.ownsFocusRequest(composition)) {
        final focusJoined = joined[c.active];
        if (focusJoined != null) {
          focusJoined();
        } else {
          nodes[c.active]?.requestFocus();
        }
      }
      final editor = editors[c.active];
      if (editor != null && c.caretAtEnd != null) {
        editor.selection = TextSelection.collapsed(
          offset: c.caretAtEnd! ? editor.text.length : 0,
        );
      }
    }
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    attach();
  }

  @override
  void didUpdateWidget(SdkToolbar old) {
    super.didUpdateWidget(old);
    if (old.controller != c || (old.child == null) != (widget.child == null)) {
      old.controller.removeListener(refresh);
      release();
      composition?.dispose();
      composition = null;
      attach();
    }
  }

  @override
  void dispose() {
    c.removeListener(refresh);
    release();
    composition?.dispose();
    for (final n in nodes.values) {
      n.dispose();
    }
    for (final e in editors.values) {
      e.dispose();
    }
    super.dispose();
  }

  void activateItem(ToolbarItem item) {
    if (c.activate(item.value) && item.kind == ToolbarKind.link) {
      widget.onNavigate?.call(item.href!);
    }
  }

  KeyEventResult key(
    ToolbarItem item,
    KeyEvent e, {
    bool handleActivation = true,
  }) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final kb = HardwareKeyboard.instance, k = e.logicalKey, v = item.value;
    if (handleActivation &&
        item.kind != ToolbarKind.input &&
        (k == LogicalKeyboardKey.enter ||
            item.kind == ToolbarKind.button && k == LogicalKeyboardKey.space)) {
      if (e is KeyDownEvent) activateItem(item);
      return KeyEventResult.handled;
    }
    final name = {
      LogicalKeyboardKey.home: 'Home',
      LogicalKeyboardKey.end: 'End',
      LogicalKeyboardKey.arrowLeft: 'ArrowLeft',
      LogicalKeyboardKey.arrowRight: 'ArrowRight',
      LogicalKeyboardKey.arrowUp: 'ArrowUp',
      LogicalKeyboardKey.arrowDown: 'ArrowDown',
    }[k];
    if (name == null) return KeyEventResult.ignored;
    final editor = editors[v], s = editor?.selection;
    return c.key(
          v,
          name,
          layout: composition,
          rtl: Directionality.of(context) == TextDirection.rtl,
          modified:
              kb.isAltPressed ||
              kb.isControlPressed ||
              kb.isMetaPressed ||
              kb.isShiftPressed,
          selection: editor == null
              ? null
              : (start: s!.start, end: s.end, length: editor.text.length),
        )
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  Widget layout(List<Widget> children) => Wrap(
    direction: c.vertical ? Axis.vertical : Axis.horizontal,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: children,
  );
  Widget part(
    ToolbarPart p, {
    ToolbarActionBuilder? actionBuilder,
    bool groupDisabled = false,
  }) {
    if (p is ToolbarSeparator) return const SdkToolbarSeparator();
    if (p is ToolbarGroup) {
      return Semantics(
        container: true,
        label: p.label,
        explicitChildNodes: true,
        child: layout(p.children.map(part).toList()),
      );
    }
    final item = p as ToolbarItem,
        id = item.value,
        node = nodes.putIfAbsent(id, () => FocusNode(debugLabel: item.label)),
        enabled =
            !c.disabled &&
            !groupDisabled &&
            !item.disabled &&
            !c.isDisabled(id);
    if (item.kind == ToolbarKind.input) {
      node.canRequestFocus = enabled || item.focusableWhenDisabled;
      node.skipTraversal = (composition?.tabStop ?? c.active) != id;
      editors.putIfAbsent(
        id,
        () => TextEditingController(text: c.fieldText(id) ?? item.initial),
      );
    }
    if (item.kind == ToolbarKind.input) {
      return Focus(
        canRequestFocus: false,
        onFocusChange: (focused) {
          if (focused) c.didFocus(id, layout: composition);
        },
        onKeyEvent: (_, e) => key(item, e),
        child: Semantics(
          label: item.label,
          enabled: enabled,
          child: SizedBox(
            width: 160,
            child: EditableText(
              controller: editors[id]!,
              focusNode: node,
              readOnly: !enabled,
              maxLines: item.multiline ? null : 1,
              onChanged: (text) => c.input(id, text),
              style: DefaultTextStyle.of(context).style,
              cursorColor: const Color(0xff222222),
              backgroundCursorColor: const Color(0xff777777),
            ),
          ),
        ),
      );
    }
    void press() {
      if (c.focusable(id)) node.requestFocus();
      activateItem(item);
    }

    if (actionBuilder != null) {
      final stop = (composition?.tabStop ?? c.active) == id;
      node.canRequestFocus = enabled || item.focusableWhenDisabled;
      node.skipTraversal = !stop;
      return Focus(
        canRequestFocus: false,
        descendantsAreTraversable: stop,
        descendantsAreFocusable: enabled || item.focusableWhenDisabled,
        onFocusChange: (focused) {
          if (focused) c.didFocus(id, layout: composition);
        },
        onKeyEvent: (_, event) => key(item, event, handleActivation: false),
        child: actionBuilder(node, enabled ? press : null),
      );
    }
    return Focus(
      focusNode: node,
      canRequestFocus: c.focusable(id),
      skipTraversal: (composition?.tabStop ?? c.active) != id,
      onFocusChange: (focused) {
        if (focused) c.didFocus(id, layout: composition);
        if (mounted) setState(() {});
      },
      onKeyEvent: (_, e) => key(item, e),
      child: Semantics(
        button: item.kind == ToolbarKind.button,
        link: item.kind == ToolbarKind.link,
        toggled: item.pressed?.call(),
        label: item.label,
        enabled: enabled,
        onTap: enabled ? press : null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: press,
          excludeFromSemantics: true,
          child: ExcludeSemantics(
            child:
                widget.itemBuilder?.call(item, node.hasFocus) ??
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    item.label,
                    style: TextStyle(
                      decoration: node.hasFocus
                          ? TextDecoration.underline
                          : null,
                    ),
                  ),
                ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    scheduleScan();
    return Semantics(
      container: true,
      label: widget.label,
      explicitChildNodes: true,
      child: _ToolbarScope(
        host: this,
        child: widget.child ?? layout(c.parts.map(part).toList()),
      ),
    );
  }
}

class _ToolbarScope extends InheritedWidget {
  const _ToolbarScope({required this.host, required super.child});
  final _ToolbarState host;
  @override
  bool updateShouldNotify(_ToolbarScope old) => true;
}

/// A stop in a toolbar for a control another widget renders, such as a
/// toggle. The control wraps itself in a [JoinedToolbarMember].
sealed class JoinedToolbar {
  bool get disabled;
  bool tabStop(String value);
  void join(String value, ToolbarItem item, VoidCallback focus);
  void leave(String value);
  void didFocus(String value);
  bool move(
    String value,
    String key, {
    bool rtl = false,
    bool modified = false,
  });

  /// Whether this joins the typed toolbar that [api] belongs to.
  bool joins(ToolbarApi api) => false;
}

class _ComposedJoint extends JoinedToolbar {
  _ComposedJoint(this._host);
  final _ToolbarState _host;
  @override
  bool get disabled => _host.c.disabled;
  @override
  bool tabStop(String value) =>
      (_host.composition?.tabStop ?? _host.c.active) == value;

  @override
  void join(String value, ToolbarItem item, VoidCallback focus) {
    _host.joined[value] = focus;
    _host.scheduleScan();
  }

  @override
  void leave(String value) {
    if (_host.joined.remove(value) != null && _host.mounted) {
      _host.scheduleScan();
    }
  }

  @override
  void didFocus(String value) =>
      _host.c.didFocus(value, layout: _host.composition);

  @override
  bool move(
    String value,
    String key, {
    bool rtl = false,
    bool modified = false,
  }) => _host.c.key(
    value,
    key,
    layout: _host.composition,
    rtl: rtl,
    modified: modified,
  );
}

typedef _TypedToolbar =
    PrimitiveInstance<SdkToolbarOptions, String?, ToolbarApi, ToolbarParts>;

/// Joins a typed [toolbarPrimitive] as one of its buttons.
class _TypedJoint extends JoinedToolbar {
  _TypedJoint(this._toolbar);
  static final _joints = Expando<_TypedJoint>();
  static _TypedJoint of(_TypedToolbar toolbar) =>
      _joints[toolbar] ??= _TypedJoint(toolbar);
  final _TypedToolbar _toolbar;
  ToolbarApi get _api => _toolbar.api;
  ToolbarItemState _view(String value) => _toolbar.parts.button.resolve(value);

  @override
  bool joins(ToolbarApi api) => identical(api, _api);
  @override
  bool get disabled => _api.disabled;
  @override
  bool tabStop(String value) => _view(value).tabStop;

  @override
  void join(String value, ToolbarItem item, VoidCallback focus) => _api.join(
    value,
    focus: focus,
    disabled: item.disabled,
    focusableWhenDisabled: item.focusableWhenDisabled,
  );

  @override
  void leave(String value) => _api.leave(value);

  @override
  void didFocus(String value) => _view(value).didFocus();

  @override
  bool move(
    String value,
    String key, {
    bool rtl = false,
    bool modified = false,
  }) => _view(value).navigate(key, rtl: rtl, modified: modified);
}

/// The nearest composed toolbar or typed [toolbarPrimitive], for controls
/// that take one of its stops.
JoinedToolbar? joinedToolbar(BuildContext context) {
  final host = context
      .dependOnInheritedWidgetOfExactType<_ToolbarScope>()
      ?.host;
  if (host != null && host.widget.child != null) return host.joint;
  final typed = toolbarPrimitive.maybeOf(context);
  return typed == null ? null : _TypedJoint.of(typed);
}

/// Marks a joined control's position in the toolbar's traversal order.
class JoinedToolbarMember extends StatelessWidget {
  const JoinedToolbarMember({
    super.key,
    required this.toolbar,
    required this.item,
    required this.child,
  });
  final JoinedToolbar toolbar;
  final ToolbarItem item;
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}

/// Builds a focusable button or link using the toolbar's node and activation.
typedef ToolbarActionBuilder = Widget Function(
  FocusNode node,
  VoidCallback? onActivate,
);

/// A toolbar control mounted by a descendant of a composed [SdkToolbar].
class SdkToolbarMember extends StatelessWidget {
  const SdkToolbarMember({super.key, required this.item, this.actionBuilder});
  final ToolbarActionBuilder? actionBuilder;
  final ToolbarItem item;
  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_ToolbarScope>();
    if (scope == null) {
      throw StateError('SdkToolbarMember requires a composed SdkToolbar.');
    }
    scope.host.scheduleScan();
    return scope.host.part(
      item,
      actionBuilder: actionBuilder,
      groupDisabled: toolbarGroupDisabled(context),
    );
  }
}

/// A labelled group of composed toolbar controls. Disabling the group keeps
/// its members focusable when their items allow it, but prevents actions.
class SdkToolbarGroup extends StatelessWidget {
  const SdkToolbarGroup({
    super.key,
    required this.label,
    this.disabled = false,
    required this.child,
  });
  final String label;
  final bool disabled;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_ToolbarScope>();
    if (scope == null) {
      throw StateError('SdkToolbarGroup requires a composed SdkToolbar.');
    }
    scope.host.scheduleScan();
    final inherited = disabled || toolbarGroupDisabled(context);
    return Semantics(
      container: true,
      label: label,
      explicitChildNodes: true,
      enabled: inherited || scope.host.c.disabled ? false : null,
      child: _ToolbarGroupScope(disabled: inherited, child: child),
    );
  }
}

class _ToolbarGroupScope extends InheritedWidget {
  const _ToolbarGroupScope({required this.disabled, required super.child});
  final bool disabled;
  @override
  bool updateShouldNotify(_ToolbarGroupScope old) => old.disabled != disabled;
}

/// Whether a disabled [SdkToolbarGroup], or a disabled group part of a typed
/// toolbar, contains [context].
bool toolbarGroupDisabled(BuildContext context) {
  if (context
          .dependOnInheritedWidgetOfExactType<_ToolbarGroupScope>()
          ?.disabled ==
      true) {
    return true;
  }
  final typed = toolbarPrimitive.maybeOf(context);
  if (typed == null) return false;
  final group = enclosingParts(context, typed)['group'];
  return group is Map && group['disabled'] == true;
}

/// A structural divider perpendicular to the nearest toolbar.
class SdkToolbarSeparator extends StatelessWidget {
  const SdkToolbarSeparator({
    super.key,
    this.builder,
    this.label = 'Separator',
  });
  final Widget Function(SeparatorRoot state)? builder;
  final String label;
  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_ToolbarScope>();
    if (scope == null) {
      throw StateError('SdkToolbarSeparator requires a toolbar ancestor.');
    }
    final vertical = !scope.host.c.vertical;
    return SdkSeparator(
      vertical: vertical,
      label: label,
      builder:
          builder ??
          (_) => SizedBox(
            width: vertical ? 1 : 16,
            height: vertical ? 16 : 1,
            child: const ColoredBox(color: Color(0xff888888)),
          ),
    );
  }
}
