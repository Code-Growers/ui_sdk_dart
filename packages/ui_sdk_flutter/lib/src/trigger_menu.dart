import 'shortcuts.dart' show appleShortcuts, shortcutPress;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'control.dart';
import 'popup_layout.dart';
import 'controller_view.dart';
import 'token_input.dart';

/// Suggestions that open when a trigger character such as @ is typed in an
/// editor.
class SdkTriggerMenu extends StatelessWidget {
  const SdkTriggerMenu({
    super.key,
    required this.label,
    required this.controller,
    this.observe = true,
    this.shortcut = 'ctrl+space',
    this.itemBuilder,
    this.arrow,
    this.keepMounted = false,
    this.pendingAnnouncement = 'Loading',
    this.editorBuilder,
    this.onOpenChangeComplete,
    this.side = PopupSide.bottom,
    this.align = PopupAlign.start,
    this.gap = 4,
    this.alignOffset = 0,
    this.arrowPadding = 6,
    this.padding = 4,
    this.emptyLabel = 'No suggestions',
    this.loadingLabel = 'Loading',
    this.errorLabel = 'Suggestions unavailable',
  });
  final String label, loadingLabel, errorLabel;

  /// Shown when nothing matches, keeping the menu open. Null closes the menu
  /// when nothing matches instead.
  final String? emptyLabel;
  final String? shortcut;
  final WidgetBuilder? editorBuilder;
  final ValueChanged<bool>? onOpenChangeComplete;

  /// Registers the menu for agent observation. A typed primitive that hosts
  /// the menu observes it instead.
  final bool observe;
  final TriggerMenuController controller;
  final PopupSide side;
  final PopupAlign align;
  final double gap, alignOffset, padding, arrowPadding;
  final bool keepMounted;
  final String pendingAnnouncement;
  final Widget Function(SelectOption, bool highlighted)? itemBuilder;
  final Widget? arrow;
  @override
  Widget build(BuildContext context) => ControllerView<bool>(
    controller: controller,
    bindObservation: observe
        ? (binding, registry) =>
              controller.bindObservation(binding, registry, label: label)
        : null,
    builder: () {
      final c = controller;
      Widget option(SelectOption item) {
        final highlighted = item.value == c.active;
        return ExcludeFocus(
          child: SdkActionControl(
            selected: highlighted,
            activate: item.disabled ? null : () => c.choose(item.value),
            child: itemBuilder?.call(item, highlighted) ?? Text(item.label),
          ),
        );
      }

      final editor = Focus(
        onKeyEvent: (_, event) {
          final binding = shortcut;
          if (binding == null ||
              event is! KeyDownEvent ||
              !matchesShortcut(
                shortcutPress(event),
                binding,
                apple: appleShortcuts,
              )) {
            return KeyEventResult.ignored;
          }
          final result = c.openTrigger(reason: TriggerMenuReason.shortcut);
          return result == null
              ? KeyEventResult.ignored
              : KeyEventResult.handled;
        },
        onFocusChange: (focused) {
          if (!focused) c.dismiss(reason: TriggerMenuReason.focusOut);
        },
        child: CallbackShortcuts(
          bindings: {
            if (c.open) ...{
              const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                  c.move(1),
              const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                  c.move(-1),
              const SingleActivator(LogicalKeyboardKey.escape): c.dismiss,
              // An editor's Ctrl or Cmd+Enter submit waits until it closes.
              const SingleActivator(LogicalKeyboardKey.enter, control: true):
                  () {},
              const SingleActivator(LogicalKeyboardKey.enter, meta: true):
                  () {},
              if (c.active != null || c.argument != null) ...{
                const SingleActivator(LogicalKeyboardKey.enter): () =>
                    c.choose(),
                const SingleActivator(LogicalKeyboardKey.tab): () =>
                    c.accept(tab: true),
              },
            },
          },
          child: _EditorPopup(
            menu: this,
            open: c.open,
            popup: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final group in optionGroups(c.items))
                  if (group.label case final label?)
                    Semantics(
                      container: true,
                      label: label,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ExcludeSemantics(child: Text(label)),
                          ...group.options.map(option),
                        ],
                      ),
                    )
                  else
                    ...group.options.map(option),
                if (c.hint case final hint?) Text(hint),
                if (c.loading ||
                    c.error != null ||
                    c.items.isEmpty && c.argument == null && emptyLabel != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      c.loading
                          ? loadingLabel
                          : c.error != null
                          ? errorLabel
                          : emptyLabel!,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      return Stack(
        children: [
          editor,
          Positioned(
            left: 0,
            top: 0,
            child: IgnorePointer(
              child: Semantics(
                container: true,
                liveRegion: true,
                label: c.announcePending ? pendingAnnouncement : null,
                child: const SizedBox(width: 1, height: 1),
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _EditorPopup extends StatefulWidget {
  const _EditorPopup({
    required this.menu,
    required this.open,
    required this.popup,
  });
  final SdkTriggerMenu menu;
  final bool open;
  final Widget popup;
  @override
  State<_EditorPopup> createState() => _EditorPopupState();
}

class _EditorPopupState extends State<_EditorPopup> {
  final key = GlobalKey<EditableTextState>();
  final portal = OverlayPortalController();
  bool reportedOpen = false;
  void Function()? unbindEmpty;

  // The built-in empty row is the menu's empty part while it has a label.
  void bindEmpty() {
    unbindEmpty?.call();
    unbindEmpty = widget.menu.emptyLabel == null
        ? null
        : widget.menu.controller.bindEmptyPart();
  }

  @override
  void initState() {
    super.initState();
    bindEmpty();
  }

  @override
  void dispose() {
    unbindEmpty?.call();
    super.dispose();
  }

  void sync() {
    if (!mounted) return;
    final visible = widget.open || widget.menu.keepMounted;
    if (Overlay.maybeOf(context) != null && visible != portal.isShowing) {
      if (visible) {
        portal.show();
      } else {
        portal.hide();
      }
    }
    if (reportedOpen == widget.open) return;
    final open = reportedOpen = widget.open;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.open == open) {
        widget.menu.onOpenChangeComplete?.call(open);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    WidgetsBinding.instance.addPostFrameCallback((_) => sync());
  }

  @override
  void didUpdateWidget(_EditorPopup old) {
    super.didUpdateWidget(old);
    if (old.menu.controller != widget.menu.controller ||
        (old.menu.emptyLabel == null) != (widget.menu.emptyLabel == null)) {
      bindEmpty();
    }
    if (old.open != widget.open ||
        old.menu.keepMounted != widget.menu.keepMounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => sync());
    }
  }

  @override
  Widget build(BuildContext context) {
    final menu = widget.menu;
    final c = menu.controller;
    final builder = menu.editorBuilder;
    if (c.editorAdapter != null && builder == null) {
      throw StateError('An external text editor needs an editorBuilder.');
    }
    final editor =
        builder?.call(context) ??
        SdkTokenInput(
          label: menu.label,
          controller: c.editor,
          editorKey: key,
          plainText: c.plainText,
        );
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          editor,
          if (widget.open || menu.keepMounted)
            Offstage(offstage: !widget.open, child: widget.popup),
        ],
      );
    }
    return OverlayPortal.overlayChildLayoutBuilder(
      controller: portal,
      child: editor,
      overlayChildBuilder: (context, info) {
        final render = key.currentState?.renderEditable;
        final overlayRender = overlay.context.findRenderObject() as RenderBox?;
        final at = c.editorSelection?.end;
        final caret = at == null ? null : c.editorAdapter?.rectAt?.call(at);
        final Rect anchor;
        if (caret != null && overlayRender != null) {
          anchor = Rect.fromPoints(
            overlayRender.globalToLocal(Offset(caret.x, caret.y)),
            overlayRender.globalToLocal(
              Offset(caret.x + caret.width, caret.y + caret.height),
            ),
          );
        } else if (render != null && render.hasSize && at != null) {
          anchor = MatrixUtils.transformRect(
            render.getTransformTo(overlayRender),
            render.getLocalRectForCaret(TextPosition(offset: at)),
          );
        } else {
          anchor = MatrixUtils.transformRect(
            info.childPaintTransform,
            Offset.zero & info.childSize,
          );
        }
        return Offstage(
          offstage: !widget.open,
          child: PopupSurfaceLayout(
            arrowPadding: menu.arrowPadding,
            arrow: menu.arrow,
            layout: PopupLayoutDelegate(
              anchor,
              menu.side,
              menu.align,
              menu.gap,
              menu.alignOffset,
              menu.padding,
              Directionality.of(context) == TextDirection.rtl,
              false,
            ),
            child: TextFieldTapRegion(
              child: SingleChildScrollView(child: widget.popup),
            ),
          ),
        );
      },
    );
  }
}
