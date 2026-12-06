import 'primitive.dart' show SdkObservationScope;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'control.dart';
import 'list_results_status.dart';
import 'list_composition.dart';
import 'shortcuts.dart'
    show
        appleShortcuts,
        registerTriggerShortcut,
        shortcutLayerActive,
        dispatchEditorShortcut,
        dispatchShortcut;

/// A searchable list of commands, as in a command palette.
class SdkCommand extends StatefulWidget {
  const SdkCommand({
    super.key,
    required this.label,
    required this.controller,
    this.observe = true,
    this.emptyLabel = 'No commands',
    this.backLabel = 'Back',
    this.moreLabel = 'Load more',
    this.loadingLabel = 'Loading',
    this.errorLabel = 'Retry',
    this.unavailableLabel = 'Unable to load commands',
    this.pendingAnnouncement = 'Loading',
    this.optionBuilder,
    this.announcement,
  });
  final String moreLabel, loadingLabel, errorLabel;
  final String unavailableLabel, pendingAnnouncement;
  final String? Function(ListResultsAnnouncement)? announcement;
  final Widget Function(CommandItem item, bool highlighted, bool pending)?
  optionBuilder;
  final String label, emptyLabel, backLabel;

  /// Registers the palette for agent observation. A typed primitive that
  /// hosts the palette observes it instead.
  final bool observe;
  final CommandController controller;
  @override
  State<SdkCommand> createState() => _Command();
}

class _Command extends State<SdkCommand> {
  final observation = ValueObservationBinding<String?>();
  CommandController get c => widget.controller;
  final shortcuts = SdkShortcutRegistry();
  late void Function() unregisterCommands, unregisterKeyboard;
  late final editor = TextEditingController(text: c.query)..addListener(edit);
  late final focus = FocusNode(onKeyEvent: handleKey);

  bool get composing =>
      editor.value.composing.isValid && !editor.value.composing.isCollapsed;

  bool _heldComposition = false;
  void edit() {
    final held = isDeferredListEdit(editor.value);
    final commit = _heldComposition && !held;
    _heldComposition = held;
    if (commit) {
      c.endComposition(editor.text);
    } else if (editor.text != c.query) {
      c.search(editor.text, composing: held);
    }
    if (editor.text != c.query) sync();
  }

  KeyEventResult handleKey(FocusNode _, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (event is KeyUpEvent || composing) return KeyEventResult.ignored;
    final key = switch (event.logicalKey) {
      LogicalKeyboardKey.pageDown => 'PageDown',
      LogicalKeyboardKey.pageUp => 'PageUp',
      LogicalKeyboardKey.keyN => 'n',
      LogicalKeyboardKey.keyP => 'p',
      LogicalKeyboardKey.arrowDown => 'ArrowDown',
      LogicalKeyboardKey.arrowUp => 'ArrowUp',
      LogicalKeyboardKey.enter => 'Enter',
      LogicalKeyboardKey.escape => 'Escape',
      LogicalKeyboardKey.backspace => 'Backspace',
      _ => null,
    };
    if (key == 'Enter' &&
        (keyboard.isControlPressed ||
            keyboard.isMetaPressed ||
            keyboard.isAltPressed) &&
        dispatchEditorShortcut(context, event)) {
      return KeyEventResult.handled;
    }
    return key != null &&
            withActivationSource(
              ChangeSource.keyboard,
              () => c.key(
                key,
                event: event,
                apple: appleShortcuts,
                control: keyboard.isControlPressed,
                meta: keyboard.isMetaPressed,
                alt: keyboard.isAltPressed,
                shift: keyboard.isShiftPressed,
              ),
            )
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  void sync() {
    if (editor.text != c.query) {
      editor.value = TextEditingValue(
        text: c.query,
        selection: TextSelection.collapsed(offset: c.query.length),
      );
    }
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    unregisterCommands = c.registerShortcuts(shortcuts);
    unregisterKeyboard = registerTriggerShortcut(
      (event) =>
          event is KeyDownEvent &&
          shortcutLayerActive(context) &&
          dispatchShortcut(shortcuts, event),
    );
    c.addListener(sync);
  }

  @override
  void didUpdateWidget(SdkCommand old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      old.controller.removeListener(sync);
      unregisterCommands();
      unregisterCommands = c.registerShortcuts(shortcuts);
      c.addListener(sync);
      sync();
    }
  }

  @override
  void dispose() {
    unregisterKeyboard();
    unregisterCommands();
    observation.dispose();
    c.removeListener(sync);
    editor.removeListener(edit);
    editor.dispose();
    focus.dispose();
    super.dispose();
  }

  Widget option(CommandItem i) => ExcludeFocus(
    child: MouseRegion(
      onHover: (_) => c.highlight(i.value, reason: CommandReason.hover),
      child: SdkActionControl(
        hint: i.shortcut == null
            ? null
            : formatShortcut(i.shortcut!, apple: appleShortcuts),
        selected: c.active == i.value,
        activateWithInput: i.disabled || c.pending(i.value)
            ? null
            : (input) => c.run(i.value, input),
        child:
            widget.optionBuilder?.call(
              i,
              c.active == i.value,
              c.pending(i.value),
            ) ??
            Text(i.label),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    c.bindObservation(
      observation,
      widget.observe
          ? SdkObservationScope.of(context, placement: observation)
          : null,
      label: widget.label,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (c.pages.isNotEmpty)
          SdkActionControl(
            button: true,
            activate: () {
              c.back();
              focus.requestFocus();
            },
            child: Text(widget.backLabel),
          ),
        Semantics(
          label: widget.label,
          child: EditableText(
            controller: editor,
            focusNode: focus,
            style: DefaultTextStyle.of(context).style,
            cursorColor: const Color(0xff222222),
            backgroundCursorColor: const Color(0xff888888),
            onSubmitted: (_) {
              if (!composing) {
                withActivationSource(ChangeSource.keyboard, () => c.run());
              }
            },
          ),
        ),
        for (final group in c.resultGroups) ...[
          if (group.key case final name?)
            Semantics(header: true, child: Text(name)),
          for (final i in group.value) option(i),
        ],
        if (c.status == AsyncOptionsStatus.loading)
          Semantics(
            liveRegion: c.filterQuery.trim().isEmpty,
            child: Text(widget.loadingLabel),
          )
        else if (c.status == AsyncOptionsStatus.error)
          if (c.canRetry)
            SdkActionControl(
              button: true,
              activate: c.retry,
              child: Text(widget.errorLabel),
            )
          else
            Semantics(liveRegion: true, child: Text(widget.unavailableLabel))
        else if (c.hasMore)
          SdkActionControl(
            button: true,
            activate: c.loadMore,
            child: Text(widget.moreLabel),
          ),
        if (c.results.isEmpty &&
            c.status == AsyncOptionsStatus.idle &&
            widget.emptyLabel.isNotEmpty)
          Semantics(liveRegion: true, child: Text(widget.emptyLabel)),
        ListResultsStatus(
          c.status == AsyncOptionsStatus.error
              ? null
              : (
                  query: c.filterQuery,
                  count: c.results.length,
                  loading: c.status == AsyncOptionsStatus.loading,
                ),
          hasEmptyPart: widget.emptyLabel.isNotEmpty,
          describe:
              widget.announcement ??
              (results) => results.loading
                  ? widget.loadingLabel
                  : describeListResults(results),
        ),
        Semantics(
          container: true,
          liveRegion: true,
          label: c.announcePending ? widget.pendingAnnouncement : null,
          child: const SizedBox(width: 1, height: 1),
        ),
      ],
    );
  }
}
