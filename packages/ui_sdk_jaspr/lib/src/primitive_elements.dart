part of 'primitive.dart';

typedef BoundDomPart = ({
  web.HTMLElement el,
  String key,
  Map<String, Object?> props,
});
final _elementReaders = Expando<List<BoundDomPart> Function(String)>();

/// Each bound checkbox's root, so its group can order them as on the page.
final _checkRoots = Expando<web.Element? Function()>();

/// Returns the connected elements of one slot in document order. The returned
/// keys and props belong to this primitive, including parts rendered in portals.
List<BoundDomPart> elements<O, S>(
  PrimitiveContext<O, S> context,
  String slot,
) => _elementReaders[context]?.call(slot) ?? const [];

extension<O, S, A, P> on _PrimitiveState<O, S, A, P> {
  /// The group's own checkboxes (not its parent checkbox) by root element.
  Map<web.HTMLElement, String> _checkNodes(CheckboxGroupApi group) {
    final members = <web.HTMLElement, String>{};
    void collect(Element element) {
      if (element is StatefulElement && element.state is _PrimitiveState) {
        final child = (element.state as _PrimitiveState).instance;
        if (child.api is CheckboxGroupApi) return;
        if (child.api case CheckApi<Object?> api) {
          if (api.group == group &&
              !api.isGroupParent &&
              api.groupValue.isNotEmpty) {
            final node =
                elements(child.context, 'root').firstOrNull?.el ??
                element.slot.target?.renderObject.node;
            if (node != null &&
                node.isConnected &&
                node.isA<web.HTMLElement>()) {
              members[node as web.HTMLElement] = api.groupValue;
            }
          }
          return;
        }
      }
      element.visitChildElements(collect);
    }

    context.visitChildElements(collect);
    return members;
  }

  Map<web.HTMLElement, String> _toggleNodes(ToggleGroupApi group) {
    final members = <web.HTMLElement, String>{};
    void collect(Element element) {
      if (element is StatefulElement && element.state is _PrimitiveState) {
        final child = (element.state as _PrimitiveState).instance;
        if (child.api is ToggleGroupApi) return;
        if (child.api case ToggleApi api) {
          if (child.context.options is ToggleOptions &&
              (child.context.options as ToggleOptions).group == group) {
            final node =
                elements(child.context, 'root').firstOrNull?.el ??
                element.slot.target?.renderObject.node;
            if (node != null &&
                node.isConnected &&
                node.isA<web.HTMLElement>() &&
                api.groupValue != null) {
              members[node as web.HTMLElement] = api.groupValue!;
            }
          }
          return;
        }
      }
      element.visitChildElements(collect);
    }

    context.visitChildElements(collect);
    return members;
  }

  void _bindToggleGroup(ToggleGroupApi api) {
    api.bindItemOrder(() {
      final nodes = _toggleNodes(api);
      return [for (final el in _inDocumentOrder(nodes)) nodes[el]!];
    });
    api.renderedItems = () sync* {
      final nodes = _toggleNodes(api);
      final secret = api.secret;
      for (final node in _inDocumentOrder(nodes)) {
        final visible = visibleObservationChoice(node, includeSecret: secret);
        yield (
          key: nodes[node]!,
          label: visible ? nativeAccessibleName(node) : null,
          disabled:
              !visible ||
              disabledObservationChoice(node) ||
              node.hasAttribute('data-disabled'),
        );
      }
    };
    _bindRenderedRoot(slot: 'group');
  }

  void _bindToolbar(ToolbarApi api) {
    final owner = instance.context;
    // Buttons, links and inputs share one roving order across their slots.
    List<BoundDomPart> items([Map<String, String>? aliases]) {
      final byElement = <web.HTMLElement, BoundDomPart>{
        for (final slot in const ['button', 'link', 'input'])
          for (final part in elements(owner, slot)) part.el: part,
      };
      // Joined controls, such as toggles, mark their root with their id.
      final joined = api.joinedIds.toSet();
      if (joined.isNotEmpty && kIsWeb) {
        final nodes = web.document.querySelectorAll('[data-toolbar-member]');
        for (var i = 0; i < nodes.length; i++) {
          final el = nodes.item(i) as web.HTMLElement;
          final id = el.getAttribute('data-toolbar-member');
          if (id != null && joined.contains(id)) {
            final authored = byElement[el];
            if (aliases != null && authored != null && authored.key != id) {
              aliases[authored.key] = id;
            }
            byElement[el] = (el: el, key: id, props: const {});
          }
        }
      }
      return [for (final el in _inDocumentOrder(byElement)) byElement[el]!];
    }

    api.bindItemOrder(() => items().map((part) => part.key));
    api.bindHidden((id) {
      final el = items().where((part) => part.key == id).firstOrNull?.el;
      return el != null && !pageShows(el);
    });
    api.bindItemAliases(() {
      final aliases = <String, String>{};
      items(aliases);
      return aliases;
    });
    api.bindFocusHandler((id) {
      final el = items().where((part) => part.key == id).firstOrNull?.el;
      if (el == null) return;
      el.focus();
      // Arrow keys enter a field at the edge they came from.
      final atEnd = api.controller.caretAtEnd;
      if (atEnd == null) return;
      if (el.isA<web.HTMLInputElement>()) {
        final input = el as web.HTMLInputElement;
        final offset = atEnd ? input.value.length : 0;
        input.setSelectionRange(offset, offset);
      } else if (el.isA<web.HTMLTextAreaElement>()) {
        final input = el as web.HTMLTextAreaElement;
        final offset = atEnd ? input.value.length : 0;
        input.setSelectionRange(offset, offset);
      }
    });
    _bindRenderedRoot();
  }

  void _bindCheck(CheckApi api) {
    final owner = instance.context;
    web.HTMLInputElement? input() {
      final el = elements(owner, 'input').firstOrNull?.el;
      return el != null && el.isA<web.HTMLInputElement>()
          ? el as web.HTMLInputElement
          : null;
    }

    // Attributes set the initial state. A form reads the live properties.
    void native() {
      if (!owner.mounted) return;
      final el = input();
      if (el == null) return;
      el.checked = api.on;
      el.indeterminate = api.mixed;
    }

    web.Element? checkedRoot;
    void checkRoot() {
      if (!SdkDevtools.enabled || !owner.mounted) return;
      final root = elements(owner, 'root').firstOrNull?.el;
      if (root == null || root == checkedRoot) return;
      checkedRoot = root;
      if (root.localName != 'input') return;
      final name = instance.definition.name;
      SdkDevtools.warn(
        "the root is an <input>, so it shows its own checked state, not the "
        "$name's. Render a button or another element, and the hidden input "
        'for forms in the `input` part.',
        component: name,
      );
    }

    api.bindFocusHandler(() => elements(owner, 'root').firstOrNull?.el.focus());
    _checkRoots[api] = () =>
        owner.mounted ? elements(owner, 'root').firstOrNull?.el : null;
    api.bindPressHandler(() {
      native();
      final el = input();
      for (final name in ['input', 'change']) {
        el?.dispatchEvent(web.Event(name, web.EventInit(bubbles: true)));
      }
    });
    void changed() => context.binding.addPostFrameCallback(() {
      native();
      checkRoot();
    });
    owner.addListener(changed);
    changed();

    final reset = ((web.Event e) {
      final form = input()?.form;
      if (form == null || e.target != form) return;
      // A reset button fires this before the fields reset, and microtasks
      // run in between. Restore once the browser has reset them.
      Timer.run(() {
        if (!owner.mounted) return;
        if (!e.defaultPrevented) api.reset();
        native();
      });
    }).toJS;
    web.document.addEventListener('reset', reset, true.toJS);
    owner.onDispose(() {
      owner.removeListener(changed);
      web.document.removeEventListener('reset', reset, true.toJS);
    });
    _bindRenderedRoot();
  }

  void _bindDialog(DialogApi api) {
    final owner = instance.context;
    api.bindTriggerResolver(
      (id) => elements(
        owner,
        'trigger',
      ).where((part) => part.key == id).firstOrNull?.el,
    );
    api.bindRenderedTriggers(
      (enabled) => _triggersUsable(['trigger'], enabled),
    );
    // The dialog recognizes its own triggers when focus or a press leaves it.
    void mark() {
      if (!owner.mounted) return;
      for (final part in elements(owner, 'trigger')) {
        if (part.el.getAttribute('data-dialog-trigger') != api.id) {
          part.el.setAttribute('data-dialog-trigger', api.id);
        }
      }
    }

    void changed() => context.binding.addPostFrameCallback(mark);
    owner.addListener(changed);
    changed();
    owner.onDispose(() => owner.removeListener(changed));
  }

  void _bindPopover(PopoverApi api) {
    final owner = instance.context;
    api.bindRenderedTriggers(
      (enabled) => _triggersUsable(['trigger'], enabled),
    );
    // The popup recognizes its own triggers when focus or a press leaves it.
    void mark() {
      if (!owner.mounted) return;
      for (final part in elements(owner, 'trigger')) {
        if (part.el.getAttribute('data-popover-owner') != api.id) {
          part.el.setAttribute('data-popover-owner', api.id);
        }
      }
    }

    void changed() => context.binding.addPostFrameCallback(mark);
    owner.addListener(changed);
    changed();
    owner.onDispose(() => owner.removeListener(changed));
  }

  void _bindCarousel(CarouselApi api) {
    final owner = instance.context;
    final c = () => api.controller;
    web.HTMLElement? viewport() => elements(owner, 'viewport').firstOrNull?.el;
    web.HTMLElement? watched, hovered;
    int? shown;
    Timer? settling;

    double extent(web.HTMLElement el) =>
        (c().vertical ? el.clientHeight : el.clientWidth).toDouble();
    double offset(web.HTMLElement el) =>
        (c().vertical ? el.scrollTop : el.scrollLeft.abs()).toDouble();
    bool rtl(web.HTMLElement el) =>
        !c().vertical && web.window.getComputedStyle(el).direction == 'rtl';

    void settle() {
      settling?.cancel();
      final el = viewport();
      if (el == null || !owner.mounted) return;
      final size = extent(el);
      if (size <= 0) return;
      // Pages the user scrolled to become the current page.
      final page = c().nearestPage(offset(el), size, interrupted: true);
      shown = page;
      if (page != c().page) c().go(page, reason: CarouselReason.scroll);
    }

    final scrolled = ((web.Event _) {
      settling?.cancel();
      settling = Timer(const Duration(milliseconds: 150), settle);
    }).toJS;
    final ended = ((web.Event _) => settle()).toJS;
    final enter = ((web.Event e) {
      if ((e as web.PointerEvent).pointerType == 'mouse') {
        c().pause(CarouselPause.hover, true);
      }
    }).toJS;
    final leave = ((web.Event e) {
      if ((e as web.PointerEvent).pointerType == 'mouse') {
        c().pause(CarouselPause.hover, false);
      }
    }).toJS;
    final visibility = ((web.Event _) => c().pause(
      CarouselPause.hidden,
      web.document.hidden,
    )).toJS;
    web.document.addEventListener('visibilitychange', visibility);

    void show({required bool animate}) {
      final el = viewport();
      if (el == null || c().disabled) return;
      final size = extent(el);
      if (size <= 0) return;
      shown = c().page;
      final to = c().page * size * (rtl(el) ? -1 : 1);
      final behavior =
          animate &&
              !web.window.matchMedia('(prefers-reduced-motion: reduce)').matches
          ? 'smooth'
          : 'instant';
      el.scrollTo(
        c().vertical
            ? web.ScrollToOptions(top: to, behavior: behavior)
            : web.ScrollToOptions(left: to, behavior: behavior),
      );
    }

    void watch() {
      if (!owner.mounted) return;
      final el = viewport();
      if (el != watched) {
        watched?.removeEventListener('scroll', scrolled);
        watched?.removeEventListener('scrollend', ended);
        watched = el;
        el?.addEventListener('scroll', scrolled);
        el?.addEventListener('scrollend', ended);
        show(animate: false);
      } else if (shown != c().page) {
        show(animate: true);
      }
      final root = elements(owner, 'root').firstOrNull?.el;
      if (root != hovered) {
        hovered?.removeEventListener('pointerenter', enter);
        hovered?.removeEventListener('pointerleave', leave);
        hovered = root;
        root?.addEventListener('pointerenter', enter);
        root?.addEventListener('pointerleave', leave);
      }
    }

    api.attach(
      reducedMotion: web.window
          .matchMedia('(prefers-reduced-motion: reduce)')
          .matches,
    );
    void changed() => context.binding.addPostFrameCallback(watch);
    owner.addListener(changed);
    changed();
    owner.onDispose(() {
      settling?.cancel();
      owner.removeListener(changed);
      web.document.removeEventListener('visibilitychange', visibility);
      watched?.removeEventListener('scroll', scrolled);
      watched?.removeEventListener('scrollend', ended);
      hovered?.removeEventListener('pointerenter', enter);
      hovered?.removeEventListener('pointerleave', leave);
    });
  }

  /// Leaves out the items whose element is marked, by the values [find] reads.
  void _bindItemPrivacy(
    void Function(
      bool Function(String value) isPrivate, {
      String? Function(String value)? confirm,
    })
    bind,
    web.HTMLElement? Function(String value) find,
  ) => bind(
    (value) {
      final el = find(value);
      return el != null && (observationOffLimits(el) || observationSecret(el));
    },
    confirm: (value) {
      final el = find(value);
      return el == null
          ? null
          : agentChoiceConfirm(el, instance.surroundingConfirm?.call());
    },
  );

  /// Adds the `data-agent-confirm` on each rendered item to the items an agent
  /// reads. One without its own part is found by its element [id].
  void _bindItemMarks(String slot, [String Function(String value)? id]) {
    instance.renderedItemMarks = () {
      final region = instance.surroundingConfirm?.call();
      final found = {
        for (final part in elements(instance.context, slot)) part.key: part.el,
      };
      return [
        for (final item in instance.definition.agentItems!(
          instance.context.options,
          instance.api,
        ))
          if (found[item.value] ??
                  (id == null
                      ? null
                      : web.document.getElementById(id(item.value)))
              case final el?)
            AgentItem(
              item.value,
              item.label,
              disabled: item.disabled,
              confirm: agentChoiceConfirm(el, region) ?? item.confirm,
            )
          else
            item,
      ];
    };
  }

  /// Reads the `data-agent-confirm` on the items an agent's step changes, for
  /// parts the app renders itself, by the values [needed] gives for each.
  /// While one isn't on the page, [show] renders it a moment, like by opening
  /// a closed list, and returns what puts the page back. The person's focus
  /// and scrolling stay where they are.
  void _bindUnseenMarks(
    List<String> slots, {
    required String Function(String value) id,
    required Iterable<String> Function(String value) needed,
    void Function()? Function(Set<String> missing)? show,
  }) {
    final owner = instance.context;
    instance.readingShowsItems = (values) =>
        show != null &&
        values.expand(needed).any((item) {
          return !slots.any(
                (slot) => elements(owner, slot).any((part) => part.key == item),
              ) &&
              web.document.getElementById(id(item)) == null;
        });
    instance.readItemMarks = (values) async {
      final wanted = {for (final value in values) value: needed(value).toSet()};
      Map<String, web.Element> onPage() {
        final parts = {
          for (final slot in slots)
            for (final part in elements(owner, slot)) part.key: part.el,
        };
        return {
          for (final item in wanted.values.expand((items) => items))
            item: ?parts[item] ?? web.document.getElementById(id(item)),
        };
      }

      Set<String> missing(Map<String, web.Element> found) => {
        for (final item in wanted.values.expand((items) => items))
          if (!found.containsKey(item)) item,
      };
      final marks = <String, String?>{};
      void read(Map<String, web.Element> found) {
        final region = instance.surroundingConfirm?.call();
        for (final MapEntry(key: item, value: el) in found.entries) {
          marks[item] = agentChoiceConfirm(el, region);
        }
      }

      var found = onPage();
      read(found);
      final unseen = missing(found);
      if (unseen.isNotEmpty && show != null) {
        final putBack = _keepPlace();
        final hide = withChangeSource(ChangeSource.agent, () => show(unseen));
        if (hide != null) {
          // The parts render in a microtask, before the page paints. Ones
          // their owner opens or loads can take longer.
          await pumpFrames();
          for (var i = 0; i < 4 && missing(onPage()).isNotEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 16));
          }
          if (owner.mounted) {
            found = onPage();
            read(found);
            withChangeSource(ChangeSource.agent, hide);
          }
          await pumpFrames();
          putBack();
          // A closing popup can hand focus back once its events ran.
          await Future<void>.delayed(Duration.zero);
          putBack();
        }
      }
      return (
        items: [
          for (final MapEntry(key: value, value: items) in wanted.entries)
            for (final item in items)
              if (marks[item] case final mark?)
                AgentItem(value, '', confirm: mark),
        ],
        unread: {
          for (final MapEntry(key: value, value: items) in wanted.entries)
            if (!items.every(marks.containsKey)) value,
        },
      );
    };
  }

  /// The last argument runs the command it belongs to, so it needs that
  /// one's mark too. The menu no longer lists the command then, so its mark
  /// is read as it's chosen, while the page still shows it.
  void _bindCommandMarks(TriggerMenuApi api) {
    TriggerOption? command;
    var seen = false;
    String? mark;
    instance.context.addListener(() {
      final chosen = api.controller.command;
      if (identical(chosen, command)) return;
      command = chosen;
      final el = chosen == null
          ? null
          : web.document.getElementById(api.optionId(chosen.value));
      seen = el != null;
      mark = el == null
          ? null
          : agentChoiceConfirm(el, instance.surroundingConfirm?.call());
    });
    final read = instance.readItemMarks!;
    instance.readItemMarks = (values) async {
      final (:items, :unread) = await read(values);
      if (api.controller.command == null) return (items: items, unread: unread);
      final arguments = values.where(
        (value) => api.controller.items.any((item) => item.value == value),
      );
      return (
        items: [
          ...items,
          if (mark case final mark?)
            for (final value in arguments) AgentItem(value, '', confirm: mark),
        ],
        unread: {...unread, if (!seen) ...arguments},
      );
    };
  }

  /// Lets the frames that are due render.
  Future<void> pumpFrames() async {
    for (var i = 0; i < 8; i++) {
      await Future<void>.value();
    }
  }

  /// Notes where focus and scrolling are. Returns what puts them back.
  void Function() _keepPlace() {
    final focused = deepFocusedElement(web.document.activeElement);
    final scrolled = <web.Element, (double, double)>{};
    void note(web.Element? from) {
      for (var el = from; el != null; el = composedParent(el)) {
        scrolled[el] = (el.scrollLeft.toDouble(), el.scrollTop.toDouble());
      }
    }

    note(focused);
    note((context as Element).slot.target?.renderObject.node?.parentElement);
    if (web.document.scrollingElement case final page?) {
      scrolled[page] = (page.scrollLeft.toDouble(), page.scrollTop.toDouble());
    }
    return () {
      final now = deepFocusedElement(web.document.activeElement);
      if (now != focused) {
        if (focused != null &&
            focused != web.document.body &&
            focused.isConnected) {
          (focused as web.HTMLElement).focus(
            web.FocusOptions(preventScroll: true),
          );
        } else {
          (now as web.HTMLElement?)?.blur();
        }
      }
      for (final MapEntry(key: el, value: (left, top)) in scrolled.entries) {
        if (el.scrollLeft != left) el.scrollLeft = left;
        if (el.scrollTop != top) el.scrollTop = top;
      }
    };
  }

  void _bindSuggestionMarks(
    SuggestionsController Function() controller,
    String Function(String value) id,
  ) => _bindUnseenMarks(
    ['item'],
    id: id,
    // A typed text that names no option has nothing to read.
    needed: (value) => [?controller().agentOption(value)?.value],
    show: (_) {
      final c = controller();
      if (c.isOpen) return null;
      c.show();
      return () => c.dismiss(imperative: true);
    },
  );

  void _bindListbox(ListboxApi api) {
    _bindItemMarks('item');
    final owner = instance.context;
    api.bindOrder(() => [for (final part in elements(owner, 'item')) part.key]);
    api.bindHidden(
      optionsHiddenIn(
        () => elements(owner, 'root').firstOrNull?.el,
        (value) => elements(
          owner,
          'item',
        ).where((part) => part.key == value).firstOrNull?.el,
      ),
    );
    api.bindFocusHandler((value) {
      final el = elements(
        owner,
        'item',
      ).where((part) => part.key == value).firstOrNull?.el;
      if (el == null) return;
      el.focus();
      el.scrollIntoView(web.ScrollIntoViewOptions(block: 'nearest'));
    });
    final reset = ((web.Event e) {
      final root = elements(owner, 'root').firstOrNull?.el;
      final form = root?.closest('form');
      if (form == null || e.target != form) return;
      // A reset button resets the fields after its event's microtasks.
      Timer.run(() {
        if (owner.mounted && !e.defaultPrevented) api.reset();
      });
    }).toJS;
    web.document.addEventListener('reset', reset, true.toJS);
    owner.onDispose(
      () => web.document.removeEventListener('reset', reset, true.toJS),
    );
    _bindRenderedRoot();
  }

  void _bindToastRegion(ToastRegionApi api) {
    final owner = instance.context;
    api.attach();
    web.HTMLElement? region() =>
        elements(owner, 'region').firstOrNull?.el ??
        elements(owner, 'list').firstOrNull?.el;
    web.HTMLElement? previous;

    final shortcutRegion = ToastShortcutRegion(
      keys: () => api.options.shortcut,
      newest: () => region()?.isConnected == true
          ? api.region.visible.firstOrNull?.order
          : null,
      focused: () => region()?.contains(web.document.activeElement) == true,
    )..attach();

    // The shortcut moves focus into the region and back out.
    final shortcut = ((web.KeyboardEvent e) {
      if (!isKeyEvent(e)) return;
      final root = region();
      if (e.defaultPrevented ||
          e.repeat ||
          root == null ||
          !shortcutRegion.takes(shortcutPress(e), apple: appleShortcuts)) {
        return;
      }
      e.preventDefault();
      if (root.contains(web.document.activeElement)) {
        final back = previous;
        previous = null;
        if (back != null && back.isConnected) back.focus();
      } else {
        previous = web.document.activeElement as web.HTMLElement?;
        final target = root.querySelector(
          'button:not([disabled]),a[href],[tabindex]:not([tabindex="-1"])',
        ) as web.HTMLElement?;
        if (target != null) {
          target.focus();
        } else {
          if (!root.hasAttribute('tabindex')) root.tabIndex = -1;
          root.focus();
        }
      }
    }).toJS;
    final blur = ((web.Event _) => api.region.pause('window')).toJS;
    final focus = ((web.Event _) => api.region.resume('window')).toJS;
    final visibility = ((web.Event _) {
      if (web.document.hidden) {
        api.region.pause('page');
      } else {
        api.region.resume('page');
      }
    }).toJS;
    final enter = ((web.Event _) => api.region.pause('hover')).toJS;
    final leave = ((web.Event _) => api.region.resume('hover')).toJS;
    final focusIn = ((web.Event _) => scheduleMicrotask(() {
      if (owner.mounted &&
          region()?.contains(web.document.activeElement) == true) {
        api.region.pause('focus');
      }
    })).toJS;
    final focusOut = ((web.Event _) => scheduleMicrotask(() {
      if (owner.mounted &&
          region()?.contains(web.document.activeElement) != true) {
        api.region.resume('focus');
      }
    })).toJS;
    const pointer = ['pointerenter', 'pointerleave', 'focusin', 'focusout'];
    final handlers = [enter, leave, focusIn, focusOut];
    web.HTMLElement? watched;
    void watch() {
      if (!owner.mounted) return;
      final root = region();
      if (root == watched) return;
      for (var i = 0; i < pointer.length; i++) {
        watched?.removeEventListener(pointer[i], handlers[i]);
        root?.addEventListener(pointer[i], handlers[i]);
      }
      watched = root;
    }

    web.document.addEventListener('keydown', shortcut);
    web.document.addEventListener('visibilitychange', visibility);
    web.window.addEventListener('blur', blur);
    web.window.addEventListener('focus', focus);
    if (web.document.hidden) api.region.pause('page');
    void changed() => context.binding.addPostFrameCallback(watch);
    owner.addListener(changed);
    changed();
    owner.onDispose(() {
      owner.removeListener(changed);
      for (var i = 0; i < pointer.length; i++) {
        watched?.removeEventListener(pointer[i], handlers[i]);
      }
      web.document.removeEventListener('keydown', shortcut);
      web.document.removeEventListener('visibilitychange', visibility);
      web.window.removeEventListener('blur', blur);
      web.window.removeEventListener('focus', focus);
    });
  }

  void _bindResizable(ResizableApi api) {
    final owner = instance.context;
    api.bindOrder(
      () => [for (final part in elements(owner, 'panel')) part.key],
    );
    api.bindAttached((controller) {
      if (controller.autoSaveId != null && !controller.hasStorage) {
        controller.bindStorage(browserResizableStorage);
      }
    });

    // The panels share the root's length less the handles'.
    ({double space, double rem})? space() {
      final root = elements(owner, 'root').firstOrNull?.el;
      final controller = api.controller;
      if (!owner.mounted || root == null || controller == null) return null;
      double along(web.Element el) {
        final rect = el.getBoundingClientRect();
        return controller.vertical ? rect.height : rect.width;
      }

      final handles = elements(
        owner,
        'handle',
      ).fold(0.0, (sum, part) => sum + along(part.el));
      final font = web.window
          .getComputedStyle(web.document.documentElement!)
          .fontSize
          .replaceAll('px', '');
      return (space: along(root) - handles, rem: double.tryParse(font) ?? 16);
    }

    void measure() {
      if (space() case final s?) api.controller?.measure(s.space, rem: s.rem);
    }

    api.bindSpace(space);

    final resize = web.ResizeObserver(
      ((JSArray<JSAny?> _, web.ResizeObserver _) => measure()).toJS,
    );
    web.Element? watched;
    final storage = ((web.StorageEvent e) {
      final controller = api.controller;
      if (controller?.autoSaveId case final id?
          when controller!.usesStorage(browserResizableStorage) &&
              e.key == resizableStorageKey(id) &&
              e.storageArea == web.window.localStorage) {
        controller.refreshSavedLayout();
      }
    }).toJS;
    web.window.addEventListener('storage', storage);
    void changed() => context.binding.addPostFrameCallback(() {
      if (!owner.mounted) return;
      final root = elements(owner, 'root').firstOrNull?.el;
      if (root != watched) {
        resize.disconnect();
        watched = root;
        if (root != null) resize.observe(root);
      }
      api.syncPanels();
      measure();
    });
    owner.addListener(changed);
    changed();
    owner.onDispose(() {
      owner.removeListener(changed);
      api.bindSpace(null);
      resize.disconnect();
      web.window.removeEventListener('storage', storage);
    });
    _bindRenderedRoot();
  }

  void _bindScrollArea(ScrollAreaApi api) {
    final owner = instance.context;
    web.HTMLElement? viewport() => elements(owner, 'viewport').firstOrNull?.el;
    web.HTMLElement? watched, hovered;

    void measure({bool scrolled = false}) {
      final el = viewport();
      if (el == null || !owner.mounted) return;
      api.controller.measure(
        ScrollAreaMetrics(
          offset: el.scrollLeft.abs().toDouble(),
          viewport: el.clientWidth.toDouble(),
          content: el.scrollWidth.toDouble(),
        ),
        ScrollAreaMetrics(
          offset: el.scrollTop.toDouble(),
          viewport: el.clientHeight.toDouble(),
          content: el.scrollHeight.toDouble(),
        ),
        scrolled: scrolled,
      );
    }

    final scrolled = ((web.Event _) => measure(scrolled: true)).toJS;
    final resize = web.ResizeObserver(
      ((JSArray<JSAny?> _, web.ResizeObserver _) => measure()).toJS,
    );
    final enter = ((web.Event _) => api.controller.hover(true)).toJS;
    final leave = ((web.Event _) => api.controller.hover(false)).toJS;

    // Right-to-left viewports scroll toward negative offsets.
    double physical(web.HTMLElement el, ScrollAreaAxis axis, double offset) =>
        axis == ScrollAreaAxis.x &&
            web.window.getComputedStyle(el).direction == 'rtl'
        ? -offset
        : offset;
    void scroll(ScrollAreaAxis axis, double offset, String behavior) {
      final el = viewport();
      if (el == null) return;
      final to = physical(el, axis, offset);
      el.scrollTo(
        axis == ScrollAreaAxis.x
            ? web.ScrollToOptions(left: to, behavior: behavior)
            : web.ScrollToOptions(top: to, behavior: behavior),
      );
    }

    api.attach(
      (axis, offset) => scroll(axis, offset, 'instant'),
      animate: (axis, offset) => scroll(
        axis,
        offset,
        web.window.matchMedia('(prefers-reduced-motion: reduce)').matches
            ? 'instant'
            : 'smooth',
      ),
    );

    void watch() {
      if (!owner.mounted) return;
      final el = viewport();
      if (el != watched) {
        watched?.removeEventListener('scroll', scrolled);
        resize.disconnect();
        watched = el;
        if (el != null) {
          el.addEventListener('scroll', scrolled);
          resize.observe(el);
          final children = el.children;
          for (var i = 0; i < children.length; i++) {
            resize.observe(children.item(i)!);
          }
        }
        measure();
      }
      final root = elements(owner, 'root').firstOrNull?.el;
      if (root != hovered) {
        hovered?.removeEventListener('pointerenter', enter);
        hovered?.removeEventListener('pointerleave', leave);
        hovered = root;
        root?.addEventListener('pointerenter', enter);
        root?.addEventListener('pointerleave', leave);
      }
    }

    void changed() => context.binding.addPostFrameCallback(watch);
    owner.addListener(changed);
    changed();
    owner.onDispose(() {
      owner.removeListener(changed);
      watched?.removeEventListener('scroll', scrolled);
      hovered?.removeEventListener('pointerenter', enter);
      hovered?.removeEventListener('pointerleave', leave);
      resize.disconnect();
    });
  }

  void _bindOtpInput(OtpInputApi api) {
    final owner = instance.context;
    web.HTMLInputElement? control() {
      final el = elements(owner, 'control').firstOrNull?.el;
      return el != null && el.isA<web.HTMLInputElement>()
          ? el as web.HTMLInputElement
          : null;
    }

    var composing = false;
    void Function()? acceptInsertion;
    OtpControlState view() =>
        (instance.parts as OtpInputParts).control.resolve(null);

    // Writes the code, validation pattern and selection to the native editor.
    void sync() {
      final input = control();
      if (input == null || composing || !owner.mounted) return;
      final state = view();
      if (input.value != state.value) input.value = state.value;
      final pattern = state.pattern(tooShort: input.validity.tooShort);
      if (input.getAttribute('pattern') != pattern) {
        if (pattern == null) {
          input.removeAttribute('pattern');
        } else {
          input.setAttribute('pattern', pattern);
        }
      }
      if (api.controller.focused &&
          (input.selectionStart != state.selection.start ||
              input.selectionEnd != state.selection.end)) {
        input.setSelectionRange(state.selection.start, state.selection.end);
      }
    }

    void read() {
      final input = control();
      if (input != null && api.controller.focused && !composing) {
        view().select(input.selectionStart ?? 0, input.selectionEnd ?? 0);
      }
    }

    void edit(OtpReason reason, {bool deleting = false}) {
      final input = control();
      if (input == null || composing) return;
      final state = view();
      final text = input.value;
      if (!input.matches(':disabled,[readonly]') && text != state.value) {
        state.edit(
          text,
          input.selectionStart ?? text.length,
          reason: reason,
          deleting: deleting,
        );
      }
      sync();
    }

    void insert(String text, OtpReason reason) {
      final input = control();
      if (input == null || input.matches(':disabled,[readonly]')) return;
      read();
      final next = api.controller.insertion(text);
      if (next == null || next.value == api.controller.editingValue) return;
      var handled = false;
      acceptInsertion = () {
        if (handled) return;
        handled = true;
        view().edit(next.value, next.caret, reason: reason);
        sync();
      };
      try {
        // The editor's native transaction lets Undo restore the old code.
        if (hasTreeFocus(input)) {
          input.setSelectionRange(0, input.value.length);
          input.ownerDocument?.execCommand('insertText', false, next.value);
        }
        if (!handled) {
          input.value = next.value;
          input.dispatchEvent(
            web.Event('input', web.EventInit(bubbles: true, composed: true)),
          );
        }
      } finally {
        acceptInsertion = null;
      }
    }

    final handlers = <String, void Function(web.Event)>{
      'focus': (_) {
        view().focus(true);
        sync();
      },
      'blur': (_) => view().focus(false),
      'compositionstart': (_) => composing = true,
      'compositionend': (_) {
        composing = false;
        edit(OtpReason.input);
      },
      'input': (event) {
        if (acceptInsertion case final accept?) {
          accept();
          return;
        }
        if (isComposingInput(event)) return;
        final type = event.isA<web.InputEvent>()
            ? (event as web.InputEvent).inputType
            : null;
        edit(switch (type) {
          'historyUndo' => OtpReason.undo,
          'historyRedo' => OtpReason.redo,
          _ => OtpReason.input,
        }, deleting: type?.startsWith('delete') ?? false);
      },
      'paste': (event) {
        final text = (event as web.ClipboardEvent).clipboardData?.getData(
          'text/plain',
        );
        if (text == null || text.isEmpty || api.locked) return;
        event.preventDefault();
        insert(text, OtpReason.paste);
      },
      'beforeinput': (event) {
        final e = event as web.InputEvent;
        if (acceptInsertion != null ||
            e.isComposing ||
            composing ||
            !e.cancelable ||
            e.inputType == 'insertFromPaste') {
          return;
        }
        final text = e.data;
        if (text == null || !e.inputType.startsWith('insert')) return;
        final clean = api.controller.normalizeInsertion(text);
        if (clean == null) {
          e.preventDefault();
        } else if (clean != text || text.length > 1) {
          e.preventDefault();
          insert(text, OtpReason.input);
        }
      },
      'keydown': (event) {
        // A keydown with no key, like the one autofill sends, isn't a key.
        if (!isKeyEvent(event)) return;
        final e = event as web.KeyboardEvent;
        final input = control();
        if (input == null ||
            composing ||
            e.altKey ||
            e.shiftKey ||
            e.ctrlKey ||
            e.metaKey ||
            e.isComposing) {
          return;
        }
        if (view().key(
          e.key,
          rtl: web.window.getComputedStyle(input).direction == 'rtl',
        )) {
          e.preventDefault();
          sync();
        }
      },
    };
    final listeners = {
      for (final entry in handlers.entries) entry.key: entry.value.toJS,
    };
    web.HTMLInputElement? attached;
    void attach() {
      final input = control();
      if (input == attached) return;
      for (final entry in listeners.entries) {
        attached?.removeEventListener(entry.key, entry.value);
        input?.addEventListener(entry.key, entry.value);
      }
      attached = input;
      if (input != null && hasTreeFocus(input)) view().focus(true);
    }

    api.bindFocusHandler(() => control()?.focus());
    void changed() => context.binding.addPostFrameCallback(() {
      if (!owner.mounted) return;
      attach();
      sync();
    });
    owner.addListener(changed);
    changed();

    final selection = ((web.Event _) {
      final input = control();
      if (input != null && web.document.activeElement == input) read();
    }).toJS;
    final reset = ((web.Event e) {
      final form = control()?.form;
      if (form == null || e.target != form) return;
      // A reset button resets the fields after its event's microtasks.
      Timer.run(() {
        if (!owner.mounted) return;
        if (!e.defaultPrevented) api.reset();
        sync();
      });
    }).toJS;
    web.document.addEventListener('selectionchange', selection);
    web.document.addEventListener('reset', reset, true.toJS);
    owner.onDispose(() {
      owner.removeListener(changed);
      for (final entry in listeners.entries) {
        attached?.removeEventListener(entry.key, entry.value);
      }
      web.document.removeEventListener('selectionchange', selection);
      web.document.removeEventListener('reset', reset, true.toJS);
    });
    _bindRenderedRoot();
  }

  void _bindAvatar(AvatarApi api) {
    final owner = instance.context;
    web.HTMLImageElement? observed;
    (String?, String?, String?, String?)? signature;
    final settled = ((web.Event e) {
      if (owner.mounted && e.target == observed) {
        api.settle(loaded: e.type == 'load');
      }
    }).toJS;
    void unlisten() {
      observed?.removeEventListener('load', settled);
      observed?.removeEventListener('error', settled);
    }

    // Reports the image part's source whenever it or its attributes change.
    void inspect() {
      if (!owner.mounted) return;
      final el = elements(owner, 'image').firstOrNull?.el;
      final image = el != null && el.isA<web.HTMLImageElement>()
          ? el as web.HTMLImageElement
          : null;
      final source = image == null
          ? null
          : (
              image.getAttribute('src'),
              image.getAttribute('srcset'),
              image.getAttribute('sizes'),
              image.getAttribute('crossorigin'),
            );
      if (observed == image && signature == source) return;
      unlisten();
      observed = image;
      signature = source;
      image?.addEventListener('load', settled);
      image?.addEventListener('error', settled);
      final hasSource =
          (source?.$1 ?? '').isNotEmpty || (source?.$2 ?? '').isNotEmpty;
      api.source(
        hasImage: image != null,
        loaded: image == null
            ? null
            : !hasSource
            ? false
            : image.complete
            ? image.naturalWidth > 0
            : null,
      );
    }

    final observer = web.MutationObserver(
      ((JSArray<JSAny?> _, web.MutationObserver _) => inspect()).toJS,
    );
    web.Element? watched;
    void watch() {
      if (!owner.mounted) return;
      final root =
          elements(owner, 'root').firstOrNull?.el ??
          elements(owner, 'image').firstOrNull?.el.parentElement;
      if (root != watched) {
        observer.disconnect();
        watched = root;
        if (root != null) {
          observer.observe(
            root,
            web.MutationObserverInit(
              subtree: true,
              childList: true,
              attributes: true,
              attributeFilter: [
                'src',
                'srcset',
                'sizes',
                'crossorigin',
              ].map((s) => s.toJS).toList().toJS,
            ),
          );
        }
      }
      inspect();
    }

    void changed() => context.binding.addPostFrameCallback(watch);
    owner.addListener(changed);
    changed();
    owner.onDispose(() {
      owner.removeListener(changed);
      observer.disconnect();
      unlisten();
    });
  }

  void _bindField(FieldApi api) {
    final owner = instance.context;
    web.Element? control() =>
        elements(owner, 'control').firstOrNull?.el ??
        web.document.getElementById(api.controlId);
    (String, Set<FieldValidity>) read() {
      final el = control();
      final (web.ValidityState? v, String message) = switch (el) {
        final web.HTMLInputElement e when e.isA<web.HTMLInputElement>() => (
          e.validity,
          e.validationMessage,
        ),
        final web.HTMLTextAreaElement e when e.isA<web.HTMLTextAreaElement>() =>
          (e.validity, e.validationMessage),
        final web.HTMLSelectElement e when e.isA<web.HTMLSelectElement>() => (
          e.validity,
          e.validationMessage,
        ),
        _ => (null, ''),
      };
      if (v == null) return ('', const {});
      return (
        message,
        {
          if (v.valueMissing) FieldValidity.valueMissing,
          if (v.typeMismatch) FieldValidity.typeMismatch,
          if (v.patternMismatch) FieldValidity.patternMismatch,
          if (v.tooLong) FieldValidity.tooLong,
          if (v.tooShort) FieldValidity.tooShort,
          if (v.rangeUnderflow) FieldValidity.rangeUnderflow,
          if (v.rangeOverflow) FieldValidity.rangeOverflow,
          if (v.stepMismatch) FieldValidity.stepMismatch,
          if (v.badInput) FieldValidity.badInput,
          if (v.customError) FieldValidity.customError,
        },
      );
    }

    bool inside(web.EventTarget? target) {
      final el = control();
      return el != null &&
          target != null &&
          target.isA<web.Node>() &&
          el.contains(target as web.Node);
    }

    // Native validation reports through the control, which may sit in a portal.
    final listener = ((web.Event e) {
      if (!owner.mounted) return;
      switch (e.type) {
        case 'invalid' when inside(e.target):
          final (message, flags) = read();
          api.reveal(message, flags);
        case 'input' || 'change' when inside(e.target):
          final (message, flags) = read();
          api.update(message, flags);
        case 'focusin' || 'focusout':
          final root = elements(owner, 'root').firstOrNull?.el;
          if (root == null) return;
          // Focus leaving for another element inside keeps the field focused.
          final next = e.type == 'focusin'
              ? e.target
              : (e as web.FocusEvent).relatedTarget;
          final target = e.target;
          if (target == null ||
              !target.isA<web.Node>() ||
              !root.contains(target as web.Node)) {
            return;
          }
          api.setFocused(
            next != null &&
                next.isA<web.Node>() &&
                root.contains(next as web.Node),
          );
        case 'reset':
          final el = control();
          final form = el == null
              ? null
              : switch (el) {
                  final web.HTMLInputElement e
                      when e.isA<web.HTMLInputElement>() =>
                    e.form,
                  final web.HTMLTextAreaElement e
                      when e.isA<web.HTMLTextAreaElement>() =>
                    e.form,
                  final web.HTMLSelectElement e
                      when e.isA<web.HTMLSelectElement>() =>
                    e.form,
                  _ => null,
                };
          if (form != null && e.target == form) {
            Timer.run(() {
              if (owner.mounted && !e.defaultPrevented) api.reset();
            });
          }
      }
    }).toJS;
    const types = [
      'invalid',
      'input',
      'change',
      'focusin',
      'focusout',
      'reset',
    ];
    for (final type in types) {
      web.document.addEventListener(type, listener, true.toJS);
    }
    // Without a control part, like a plain input, the field finds its control
    // and gives it the field's name. The element the field named and the name
    // it gave follow the field's own; another element with that name chose it
    // itself.
    ({web.Element el, String? name})? gave;
    web.Element? watchedRoot;
    void name() {
      if (!owner.mounted || elements(owner, 'control').isNotEmpty) return;
      final root = elements(owner, 'root').firstOrNull?.el;
      if (root == null) return;
      final controls = root.querySelectorAll('input, select, textarea');
      web.Element? named;
      for (var i = 0; named == null && i < controls.length; i++) {
        final control = controls.item(i)! as web.Element;
        if (fieldReaches(root, control)) named = control;
      }
      if (named == null) return;
      final own = named.getAttribute('name');
      if (own != null && (gave?.el != named || own != gave!.name)) return;
      final next = api.options.name;
      if (next != null && next.isNotEmpty) {
        if (own != next) named.setAttribute('name', next);
      } else if (own != null) {
        named.removeAttribute('name');
      }
      gave = (el: named, name: next);
    }

    final controls = web.MutationObserver(
      ((JSArray<web.MutationRecord> _, web.MutationObserver _) => name()).toJS,
    );
    void watchControl() {
      if (!owner.mounted) return;
      final root = elements(owner, 'root').firstOrNull?.el;
      if (root != watchedRoot) {
        controls.disconnect();
        watchedRoot = root;
        if (root != null) {
          controls.observe(
            root,
            web.MutationObserverInit(childList: true, subtree: true),
          );
        }
      }
      name();
    }

    void controlChanged() => context.binding.addPostFrameCallback(watchControl);
    owner.addListener(controlChanged);
    final stopOptions = owner.onOptions((_) => controlChanged());
    controlChanged();
    owner.onDispose(() {
      owner.removeListener(controlChanged);
      stopOptions();
      controls.disconnect();
      for (final type in types) {
        web.document.removeEventListener(type, listener, true.toJS);
      }
    });
    _bindRenderedRoot();
  }

  void _bindTextInput(TextInputApi api) {
    final owner = instance.context;
    final slot = api.password ? 'control' : 'root';
    web.HTMLElement? control() => elements(owner, slot).firstOrNull?.el;
    web.HTMLFormElement? form() => switch (control()) {
      final web.HTMLInputElement input when input.isA<web.HTMLInputElement>() =>
        input.form,
      final web.HTMLTextAreaElement area
          when area.isA<web.HTMLTextAreaElement>() =>
        area.form,
      _ => null,
    };
    MeasuredTextarea? sizing;
    var fitted = false;
    web.HTMLElement? bound;

    // A password stays private while its page shows it as text.
    bool isSensitive() {
      final el = control();
      if (el?.getAttribute('type')?.toLowerCase() == 'password') {
        api.controller.notePassword();
      }
      return api.controller.holdsPassword ||
          el != null && sensitiveObservationInput(el);
    }

    final marked = instance.resolveRenderedSecret;
    instance.resolveRenderedSecret = () =>
        isSensitive() || marked?.call() == true;

    // A textarea keeps its edited value when its text content changes.
    void native() {
      if (!owner.mounted) return;
      isSensitive();
      final el = control();
      if (el != null && el != bound) {
        bound = el;
        readBackDefault(el, api.controller);
      }
      if (el != null && el.isA<web.HTMLTextAreaElement>()) {
        final area = el as web.HTMLTextAreaElement;
        if (area.value != api.value) area.value = api.value;
        final sizesItself = web.CSS.supports('field-sizing', 'content');
        if (sizesItself && api.options.autoResize) {
          area.style.setProperty('field-sizing', 'content');
          fitted = true;
        } else if (fitted) {
          area.style.removeProperty('field-sizing');
          fitted = false;
        }
        if (!api.options.autoResize || sizesItself) {
          sizing?.dispose();
          sizing = null;
        } else if (sizing?.area != area) {
          sizing?.dispose();
          sizing = MeasuredTextarea(area);
        } else {
          sizing!.fit();
        }
      } else if (el != null && el.isA<web.HTMLInputElement>()) {
        final input = el as web.HTMLInputElement;
        if (input.value != api.value) input.value = api.value;
      }
    }

    void changed() => context.binding.addPostFrameCallback(native);
    owner.addListener(changed);
    changed();

    final formEvent = ((web.Event e) {
      final target = form();
      if (target == null || e.target != target) return;
      if (e.type == 'submit') {
        api.hide(PasswordReason.submit);
        return;
      }
      // A reset button fires this before the fields reset, and microtasks
      // run in between. Restore once the browser has reset them.
      Timer.run(() {
        if (!owner.mounted) return;
        if (!e.defaultPrevented) api.reset();
        native();
      });
    }).toJS;
    final pageHidden = ((web.Event _) => api.hide(
      PasswordReason.pageHidden,
    )).toJS;
    web.document.addEventListener('reset', formEvent, true.toJS);
    web.document.addEventListener('submit', formEvent, true.toJS);
    web.window.addEventListener('pagehide', pageHidden);
    owner.onDispose(() {
      owner.removeListener(changed);
      sizing?.dispose();
      web.document.removeEventListener('reset', formEvent, true.toJS);
      web.document.removeEventListener('submit', formEvent, true.toJS);
      web.window.removeEventListener('pagehide', pageHidden);
    });
    _bindRenderedRoot();
    // The page can change the type with a build of its own.
    final sync = syncRenderedRoot;
    syncRenderedRoot = () {
      if (owner.mounted) isSensitive();
      sync?.call();
    };
  }

  void _bindNumberInput(NumberInputApi api) {
    final owner = instance.context;
    web.HTMLInputElement? input(String slot) {
      final el = elements(owner, slot).firstOrNull?.el;
      return el != null && el.isA<web.HTMLInputElement>()
          ? el as web.HTMLInputElement
          : null;
    }

    // Listeners of form events read the new value before Jaspr renders it.
    void native() {
      if (owner.mounted) {
        input('hidden-input')?.value = api.controller.formValue;
      }
    }

    api.bindFocusHandler(
      () => elements(owner, 'control').firstOrNull?.el.focus(),
    );
    api.bindFormEventHandler((event) {
      native();
      input('hidden-input')
          ?.dispatchEvent(web.Event(event.name, web.EventInit(bubbles: true)));
    });

    final reset = ((web.Event e) {
      final form = input('hidden-input')?.form ?? input('control')?.form;
      if (form == null || e.target != form) return;
      // A reset button fires this before the fields reset, and microtasks
      // run in between. Restore once the browser has reset them.
      Timer.run(() {
        if (!owner.mounted) return;
        if (!e.defaultPrevented) api.reset();
        native();
      });
    }).toJS;
    web.document.addEventListener('reset', reset, true.toJS);

    // Like SdkNumberInput, a field without a locale follows the page language.
    void inheritLocale() => context.binding.addPostFrameCallback(() {
      final root =
          elements(owner, 'root').firstOrNull?.el ??
          elements(owner, 'control').firstOrNull?.el;
      if (mounted && owner.mounted && root != null) {
        api.inheritLocale(pageLocale(root));
      }
    });
    inheritLocale();
    owner.onOptions((_) => inheritLocale());

    web.HTMLInputElement? editor;
    final focusIn = ((web.Event _) {
      if (editor case final el?) {
        focusNumberEditor(el, () => api.controller, () {
          if (editor == el) api.setFocused(true);
        });
      }
    }).toJS;
    // Chrome blurs a focused field as it leaves the page, in the middle of a
    // render. Report it once the render is done, unless focus came back.
    final focusOut = ((web.Event _) {
      scheduleMicrotask(() {
        if (!owner.mounted || editor?.matches(':focus') == true) return;
        api.setFocused(false);
      });
    }).toJS;
    void bindEditor(web.HTMLInputElement? next) {
      if (next == editor) return;
      editor?.removeEventListener('focusin', focusIn);
      editor?.removeEventListener('focusout', focusOut);
      editor = next;
      if (next == null) return;
      next.addEventListener('focusin', focusIn);
      next.addEventListener('focusout', focusOut);
      if (next.matches(':focus')) focusIn.callAsFunction(null, web.Event(''));
    }

    void rendered() => context.binding.addPostFrameCallback(() {
      if (mounted && owner.mounted) bindEditor(input('control'));
    });
    owner.addListener(rendered);
    rendered();
    owner.onDispose(() {
      owner.removeListener(rendered);
      bindEditor(null);
      web.document.removeEventListener('reset', reset, true.toJS);
    });
    _bindRenderedRoot();
  }

  void _bindRating(RatingApi api) {
    final owner = instance.context;
    web.HTMLElement? part(String slot, double score) => elements(
      owner,
      slot,
    ).where((part) => part.key == ratingFormValue(score)).firstOrNull?.el;

    // Attributes set the initial state. A form reads the live properties.
    void native() {
      if (!owner.mounted) return;
      final checked = api.controller.radio.value;
      for (final part in elements(owner, 'input')) {
        if (part.el.isA<web.HTMLInputElement>()) {
          (part.el as web.HTMLInputElement).checked =
              checked != null && part.key == ratingFormValue(checked);
        }
      }
    }

    api.bindFocusHandler((score) => part('radio', score)?.focus());
    api.bindPressHandler((score) {
      native();
      final el = part('input', score);
      for (final name in ['input', 'change']) {
        el?.dispatchEvent(web.Event(name, web.EventInit(bubbles: true)));
      }
    });
    void changed() => context.binding.addPostFrameCallback(native);
    owner.addListener(changed);
    changed();

    final reset = ((web.Event e) {
      final inputs = elements(owner, 'input');
      final first = inputs.firstOrNull?.el;
      final form = first != null && first.isA<web.HTMLInputElement>()
          ? (first as web.HTMLInputElement).form
          : null;
      if (form == null || e.target != form) return;
      // A reset button fires this before the fields reset, and microtasks
      // run in between. Restore once the browser has reset them.
      Timer.run(() {
        if (!owner.mounted) return;
        if (!e.defaultPrevented) api.reset();
        native();
      });
    }).toJS;
    web.document.addEventListener('reset', reset, true.toJS);
    owner.onDispose(() {
      owner.removeListener(changed);
      web.document.removeEventListener('reset', reset, true.toJS);
    });
    _bindRenderedRoot();
  }

  void _bindSlider(SliderApi api) {
    final owner = instance.context;
    web.HTMLElement? part(String slot, [int? index]) => elements(owner, slot)
        .where((part) => index == null || part.props['index'] == index)
        .firstOrNull
        ?.el;
    web.HTMLInputElement? input(String slot, [int? index]) {
      final el = part(slot, index);
      return el != null && el.isA<web.HTMLInputElement>()
          ? el as web.HTMLInputElement
          : null;
    }

    // The track decides the travel; the control stands in without one.
    api.bindTravel(() {
      final control = part('control');
      final track = part('track') ?? control;
      if (control == null || track == null) return null;
      var box = track.getBoundingClientRect();
      if ((api.vertical ? box.height : box.width) <= 0) {
        box = control.getBoundingClientRect();
      }
      // Edge-aligned thumbs travel a thumb's size less than the track.
      final thumb = api.thumbAlignment == SliderThumbAlignment.edge
          ? part('thumb')?.getBoundingClientRect()
          : null;
      return SliderTravel(
        start: api.vertical ? box.top : box.left,
        extent: api.vertical ? box.height : box.width,
        vertical: api.vertical,
        rtl: web.window.getComputedStyle(control).direction == 'rtl',
        thumbExtent: (api.vertical ? thumb?.height : thumb?.width) ?? 0,
      );
    });
    api.bindFocusHandler((index) {
      (part('thumb-input', index) ?? part('thumb', index))?.focus();
    });

    // Attributes set the initial values. A form reads the live properties.
    void native() {
      if (!owner.mounted) return;
      input('input')?.value = api.controller.formValue;
      for (var i = 0; i < api.controller.length; i++) {
        input('thumb-input', i)?.value = '${api.controller.valueAt(i)}';
      }
    }

    api.bindFormEventHandler((event) {
      native();
      input('input')
          ?.dispatchEvent(web.Event(event.name, web.EventInit(bubbles: true)));
    });
    void changed() => context.binding.addPostFrameCallback(native);
    owner.addListener(changed);
    changed();

    final reset = ((web.Event e) {
      final form = input('input')?.form ?? input('thumb-input', 0)?.form;
      if (form == null || e.target != form) return;
      // A reset button fires this before the fields reset, and microtasks
      // run in between. Restore once the browser has reset them.
      Timer.run(() {
        if (!owner.mounted) return;
        if (!e.defaultPrevented) api.reset();
        native();
      });
    }).toJS;
    web.document.addEventListener('reset', reset, true.toJS);

    // Like SdkSlider, a slider without a locale follows the page language.
    void inheritLocale() => context.binding.addPostFrameCallback(() {
      final root = part('root');
      if (mounted && owner.mounted && root != null) {
        api.inheritLocale(pageLocale(root));
      }
    });
    inheritLocale();
    owner.onOptions((_) => inheritLocale());
    owner.onDispose(() {
      owner.removeListener(changed);
      web.document.removeEventListener('reset', reset, true.toJS);
    });
    _bindRenderedRoot();
  }

  void _bindTabs(TabsApi api) {
    _bindItemMarks('tab');
    final owner = instance.context;
    web.HTMLElement? tab(String value) => elements(
      owner,
      'tab',
    ).where((part) => part.key == value).firstOrNull?.el;
    api.bindItemOrder(() => elements(owner, 'tab').map((part) => part.key));
    api.bindFocusHandler((value) => tab(value)?.focus());
    api.bindFollowHandler((value) {
      final el = tab(value);
      // One a person can't reach isn't followed.
      if (el != null && el.matches('a[href]') && pageShows(el)) el.click();
    });
    api.bindItemInert((value) {
      final el = tab(value);
      return el != null && composedClosest(el, '[inert]') != null;
    });
    web.HTMLElement? revealed;
    void changed() => context.binding.addPostFrameCallback(() {
      if (!owner.mounted) return;
      final key = api.value;
      final selected = key == null ? null : tab(key);
      final list = elements(owner, 'list').firstOrNull?.el;
      if (selected == null || list == null || selected == revealed) return;
      revealed = selected;
      revealListOption(
        selected,
        list,
        horizontal: api.controller.orientation.name == 'horizontal',
      );
    });
    owner.addListener(changed);
    owner.onDispose(() => owner.removeListener(changed));
    changed();
    _bindItemPrivacy(api.bindItemPrivacy, tab);
    api.bindItemLabels((value) {
      final el = tab(value);
      if (el == null) return null;
      final label = nativeAccessibleName(el);
      return label.isEmpty ? null : label;
    });
  }

  void _bindStepper(StepperApi api) {
    final owner = instance.context;
    api.bindItemConfirms((value) {
      final region = instance.surroundingConfirm?.call();
      final parts = [
        for (final slot in ['item', 'trigger']) ...elements(owner, slot),
      ];
      final own = parts.where((part) => part.key == value);
      if (parts.isNotEmpty && own.isEmpty) {
        return "Whether a step that isn't shown needs approval can't be read";
      }
      final marks = {
        for (final part in own) ?agentChoiceConfirm(part.el, region),
      };
      return marks.isEmpty ? null : marks.join('; ');
    });

    // A field whose panel leaves with its step, like after a form's submit,
    // hands focus to the step that holds the tab stop.
    final recovery = FocusRecovery<void, web.HTMLElement>(
      fallback: (_) {
        if (!owner.mounted) return null;
        final stop = api.controller.tabStop;
        final trigger = elements(
          owner,
          'trigger',
        ).where((part) => part.key == stop).firstOrNull?.el;
        if (trigger == null) api.focus();
        return trigger;
      },
      activeElement: () {
        final active = deepFocusedElement(web.document.activeElement);
        return active == web.document.body ? null : active;
      },
      contains: (element, node) =>
          node != null && element.contains(node as web.Node),
      focusElement: (element) => element.focus(),
      isConnected: (node) => (node as web.Node).isConnected,
    );
    final panels = <web.HTMLElement, void Function()>{};
    void report(web.Event event, void Function(web.HTMLElement panel) tell) {
      final target = event.composedPath().toDart.firstOrNull as web.Node?;
      panels.keys.where((el) => el.contains(target)).forEach(tell);
    }

    final focusIn = ((web.Event event) {
      report(event, recovery.focusIn);
    }).toJS;
    final focusOut = ((web.Event event) {
      report(event, recovery.focusOut);
    }).toJS;
    web.document.addEventListener('focusin', focusIn);
    web.document.addEventListener('focusout', focusOut);
    owner.onDispose(() {
      web.document.removeEventListener('focusin', focusIn);
      web.document.removeEventListener('focusout', focusOut);
    });

    _bindSurroundingFieldset();
    final fieldset = syncRenderedRoot!;
    syncRenderedRoot = () {
      fieldset();
      if (!owner.mounted || !mounted) return;
      final now = {for (final part in elements(owner, 'panel')) part.el};
      for (final el in panels.keys.toSet().difference(now)) {
        panels.remove(el)!();
      }
      for (final el in now) {
        panels[el] ??= recovery.bind(el, '', null);
      }
    };
  }

  void _bindCheckboxGroup(CheckboxGroupApi api) {
    final owner = instance.context;
    web.HTMLInputElement? input() {
      final el = elements(owner, 'group-input').firstOrNull?.el;
      return el != null && el.isA<web.HTMLInputElement>()
          ? el as web.HTMLInputElement
          : null;
    }

    // The required proxy reads the live selection, as a form does.
    void native() {
      if (owner.mounted) input()?.checked = api.value.isNotEmpty;
    }

    void changed() => context.binding.addPostFrameCallback(native);
    owner.addListener(changed);
    changed();
    // Focus goes to the first enabled checkbox on the page, whatever order
    // the checkboxes joined in.
    // Agents read the grouped checkboxes in page order with their names.
    api.renderedItems = () sync* {
      final nodes = _checkNodes(api);
      final secret = api.secret;
      for (final node in _inDocumentOrder(nodes)) {
        final visible = visibleObservationChoice(node, includeSecret: secret);
        yield (
          key: nodes[node]!,
          label: visible ? nativeAccessibleName(node) : null,
          disabled:
              !visible ||
              disabledObservationChoice(node) ||
              node.hasAttribute('data-disabled'),
        );
      }
    };
    api.renderedDisabled = () => [
      for (final MapEntry(key: node, value: value) in _checkNodes(api).entries)
        if (disabledObservationChoice(node) ||
            node.hasAttribute('data-disabled'))
          value,
    ];
    api.bindMemberOrder((a, b) {
      final first = _checkRoots[a]?.call(), second = _checkRoots[b]?.call();
      if (first == null || second == null || first == second) return 0;
      return (first.compareDocumentPosition(second) & 4) != 0 ? -1 : 1;
    });

    final reset = ((web.Event e) {
      final group = elements(owner, 'group').firstOrNull?.el;
      final form = input()?.form ?? group?.closest('form');
      if (form == null || e.target != form) return;
      // A reset button fires this before the fields reset, and microtasks
      // run in between. Restore once the browser has reset them.
      Timer.run(() {
        if (!owner.mounted) return;
        if (!e.defaultPrevented) api.reset();
        native();
      });
    }).toJS;
    web.document.addEventListener('reset', reset, true.toJS);
    owner.onDispose(() {
      owner.removeListener(changed);
      web.document.removeEventListener('reset', reset, true.toJS);
    });
    _bindRenderedRoot(slot: 'group');
  }

  void _bindRadioGroup(RadioGroupApi api) {
    final owner = instance.context;
    final items = api.itemSlot;
    _bindItemMarks(items);
    web.HTMLElement? radio(String value) => elements(
      owner,
      items,
    ).where((part) => part.key == value).firstOrNull?.el;
    List<web.HTMLInputElement> inputs() => [
      for (final part in elements(owner, 'input'))
        if (part.el.isA<web.HTMLInputElement>())
          part.el as web.HTMLInputElement,
    ];

    // Attributes set the initial state. A form reads the live properties.
    void native() {
      if (!owner.mounted) return;
      for (final part in elements(owner, 'input')) {
        if (part.el.isA<web.HTMLInputElement>()) {
          (part.el as web.HTMLInputElement).checked = api.value == part.key;
        }
      }
      if (items == 'item') {
        var changed = false;
        for (final part in elements(owner, items)) {
          final id = api.toolbarItemId(part.key);
          if (part.el.getAttribute('data-toolbar-member') == id) continue;
          if (id == null) {
            part.el.removeAttribute('data-toolbar-member');
          } else {
            part.el.setAttribute('data-toolbar-member', id);
          }
          changed = true;
        }
        if (changed) api.toolbar?.refreshJoinedOrder();
      }
    }

    api.bindItemOrder(() => elements(owner, items).map((part) => part.key));
    api.bindFocusHandler((value) => radio(value)?.focus());
    _bindItemPrivacy(api.bindItemPrivacy, radio);
    api.bindItemLabels((value) {
      final el = radio(value);
      if (el == null) return null;
      final label = nativeAccessibleName(el);
      return label.isEmpty ? null : label;
    });
    api.bindPressHandler((value) {
      native();
      final el = elements(
        owner,
        'input',
      ).where((part) => part.key == value).firstOrNull?.el;
      for (final name in ['input', 'change']) {
        el?.dispatchEvent(web.Event(name, web.EventInit(bubbles: true)));
      }
    });
    void changed() => context.binding.addPostFrameCallback(native);
    owner.addListener(changed);
    changed();

    final focus = ((web.Event event) {
      if (api.toolbar case final toolbar?) {
        final target = event.composedPath().toDart.firstOrNull;
        for (final part in elements(owner, items)) {
          if (api.toolbarItemId(part.key) case final id?
              when part.el == target) {
            toolbar.joinedItem(id).didFocus();
            break;
          }
        }
      }
    }).toJS;
    if (items == 'item') web.document.addEventListener('focusin', focus);

    final reset = ((web.Event e) {
      final form = inputs().firstOrNull?.form;
      if (form == null || e.target != form) return;
      // A reset button fires this before the fields reset, and microtasks
      // run in between. Restore once the browser has reset them.
      Timer.run(() {
        if (!owner.mounted) return;
        if (!e.defaultPrevented) api.reset();
        native();
      });
    }).toJS;
    web.document.addEventListener('reset', reset, true.toJS);
    owner.onDispose(() {
      owner.removeListener(changed);
      web.document.removeEventListener('reset', reset, true.toJS);
      if (items == 'item') web.document.removeEventListener('focusin', focus);
    });
    _bindRenderedRoot(slot: api.groupSlot);
  }

  void _bindCalendar(CalendarApi api) {
    final owner = instance.context;
    _bindCalendarFocus(api.bindFocusHandler, () => api.controller);

    // Like SdkCalendar, a calendar without a locale follows the page language.
    void inheritLocale() {
      if (!kIsWeb) return;
      context.binding.addPostFrameCallback(() {
        final root = elements(owner, 'root').firstOrNull?.el;
        if (mounted && owner.mounted && root != null) {
          api.controller.setInheritedLocale(pageLocale(root));
        }
      });
    }

    inheritLocale();
    owner.onOptions((_) => inheritLocale());
  }

  /// Focuses the rendered day part for a calendar's focused date.
  void _bindCalendarFocus(
    void Function(void Function(DateTime day) focus) bind,
    CalendarController Function() controller,
  ) {
    final owner = instance.context;
    bool focusDay() {
      final key = isoDay(controller().focused);
      for (final part in elements(owner, 'day')) {
        if (part.key != key ||
            composedClosest(part.el, '[inert], [hidden]') != null ||
            part.el.getClientRects().length == 0) {
          continue;
        }
        part.el.focus();
        return true;
      }
      return false;
    }

    var pending = false;
    // Focus moves after the calendar renders the new day, which may be in
    // another month.
    bind((_) {
      if (pending || !kIsWeb) return;
      pending = true;
      scheduleMicrotask(() {
        if (!mounted || !owner.mounted || focusDay()) {
          pending = false;
          return;
        }
        context.binding.addPostFrameCallback(() {
          pending = false;
          if (mounted && owner.mounted) focusDay();
        });
      });
    });
  }

  void _bindAccordion(AccordionApi api) {
    final owner = instance.context;
    void focus(String key) {
      for (final entry in elements(owner, 'trigger')) {
        if (entry.key == key) {
          entry.el.focus();
          return;
        }
      }
    }

    void focusFirst() => elements(owner, 'trigger').firstOrNull?.el.focus();
    api.renderedChoices = () => observedAccordionTriggers(
      api.controller,
      elements(owner, 'trigger').map(
        (part) => (
          key: part.key,
          el: part.el,
          disabled: part.props['disabled'] == true || api.disabled,
        ),
      ),
      region: instance.surroundingConfirm?.call(),
    );
    var order = <String>[];
    var notifyPending = false;
    _bindRenderedRoot(
      onItems: (entries) {
        final next = entries.map((entry) => entry.key).toList();
        if (next.length == order.length &&
            next.indexed.every((entry) => order[entry.$1] == entry.$2)) {
          return;
        }
        order = next;
        if (notifyPending) return;
        notifyPending = true;
        scheduleMicrotask(() {
          notifyPending = false;
          if (owner.mounted) owner.notifyListeners();
        });
      },
    );
    api.bindFocusHandler(focus, focusFirst: focusFirst, itemOrder: () => order);
  }

  /// Whether a person can use a rendered trigger now, or null while none is.
  bool? _triggersUsable(
    List<String> slots,
    bool Function(Map<String, Object?> props) enabled,
  ) {
    if (!mounted) return null;
    final triggers = [
      for (final slot in slots) ...elements(instance.context, slot),
    ];
    return triggers.isEmpty
        ? null
        : triggers.any(
            (part) =>
                enabled(part.props) && !disabledObservationChoice(part.el),
          );
  }

  /// Follows the disabled fieldsets around what the primitive renders.
  void _bindSurroundingFieldset() {
    final owner = instance.context;
    late final web.MutationObserver observer;
    void sync() {
      if (!owner.mounted || !mounted) return;
      observer.disconnect();
      final root = _markedPlace(
        context as Element,
        (context as Element).slot.target?.renderObject.node,
      );
      for (web.Node? node = root?.parentNode; node != null;) {
        final options = web.MutationObserverInit(childList: true);
        if (node.nodeName == 'FIELDSET') {
          options.attributeFilter = ['disabled'.toJS].toJS;
        }
        observer.observe(node, options);
        node =
            node.parentNode ??
            (node.isA<web.ShadowRoot>() ? (node as web.ShadowRoot).host : null);
      }
      owner.setFormDisabled(root != null && lockedByFieldset(root));
    }

    observer = web.MutationObserver(sync.toJS);
    syncRenderedRoot = sync;
    owner.onDispose(() => observer.disconnect());
  }

  void _bindRenderedRoot({
    String slot = 'root',
    void Function(List<BoundDomPart>)? onItems,
  }) {
    final owner = instance.context;
    late final web.MutationObserver observer;
    void sync() {
      if (!owner.mounted) return;
      final entries = onItems == null
          ? const <BoundDomPart>[]
          : elements(owner, 'item');
      // Watch moves of items and their containers, including portal ancestors.
      final parents = <web.Node>{};
      void watchParents(web.Node? node) {
        while (node != null && parents.add(node)) {
          node =
              node.parentNode ??
              (node.isA<web.ShadowRoot>()
                  ? (node as web.ShadowRoot).host
                  : null);
        }
      }

      final root = (context as Element).slot.target?.renderObject.node;
      final boundRoot =
          elements(owner, slot).firstOrNull?.el ??
          (root != null && root.isA<web.Element>()
              ? root as web.Element
              : null);
      final fieldsets = boundRoot == null
          ? <web.Element>{}
          : ancestorFieldsets(boundRoot).toSet();
      if (boundRoot != null) watchParents(boundRoot.parentNode);
      watchParents(root);
      for (final entry in entries) {
        watchParents(entry.el.parentNode);
      }
      observer.disconnect();
      for (final parent in parents) {
        final options = web.MutationObserverInit(
          childList: true,
          subtree: parent == root,
        );
        if (fieldsets.contains(parent)) {
          options.attributeFilter = ['disabled'.toJS].toJS;
        }
        observer.observe(parent, options);
      }
      owner.setFormDisabled(
        boundRoot != null && disabledByFieldset(boundRoot, fieldsets),
      );
      onItems?.call(entries);
    }

    observer = web.MutationObserver(sync.toJS);
    syncRenderedRoot = sync;
    owner.onDispose(() => observer.disconnect());
  }

  List<BoundDomPart> _elements(String slot) {
    final found = <web.HTMLElement, List<BoundDomPart>>{};
    web.HTMLElement? renderedRoot(Element element) {
      if (!element.mounted) return null;
      final child = element.component;
      if (child is SdkPrimitive &&
          (instance.api is! ToolbarApi ||
              child.definition != togglePrimitive)) {
        return null;
      }
      if (child is DomComponent &&
          child.attributes?.containsKey('data-portal-source') != true &&
          element is RenderObjectElement) {
        final node = element.renderObject.node;
        return node != null && node.isConnected && node.isA<web.HTMLElement>()
            ? node as web.HTMLElement
            : null;
      }
      web.HTMLElement? result;
      element.visitChildElements(
        (descendant) => result ??= renderedRoot(descendant),
      );
      return result;
    }

    void add(
      Element element,
      Map<String, Object?> props, {
      bool wrapper = false,
    }) {
      final node = wrapper
          ? renderedRoot(element)
          : element.slot.target?.renderObject.node;
      if (node == null || !node.isConnected || !node.isA<web.HTMLElement>()) {
        return;
      }
      final el = node as web.HTMLElement;
      final part = (
        el: el,
        key: (props['id'] ?? props['value'] ?? '').toString(),
        props: props,
      );
      final entries = found[el] ??= [];
      // Fallback wrappers are resolved after their children. On a shared
      // element, preserve the outer-to-inner declaration order.
      if (wrapper) {
        entries.insert(0, part);
      } else {
        entries.add(part);
      }
    }

    bool collect(
      Element element,
      Map<String, Object?> ancestors,
      String? authoredSlot,
      Map<String, Object?>? authoredProps,
    ) {
      // As the page lets go of it, its parts leave first.
      if (!element.mounted) return false;
      final child = element.component;
      if (child is SdkPrimitive) return false;
      final schemaPart =
          child is SdkPrimitivePart && element is StatefulElement;
      if (schemaPart) {
        final state = element.state as _PrimitivePartState;
        if (state.renderedProps case final resolved?) {
          authoredSlot = child.slot;
          authoredProps = resolved.own;
          ancestors = {...ancestors, child.slot: resolved.inherited};
        }
      }
      var hasBinding = false;
      if (child is SdkDomPart) {
        final declared =
            instance.definition.schema?.slots.containsKey(child.slot) ?? false;
        final authored = child.slot == authoredSlot ? authoredProps : null;
        final resolved = declared
            ? instance.resolvePart(
                child.slot,
                child.attributes,
                authored ?? const {},
                ancestors,
              )
            : null;
        if (resolved != null) {
          ancestors = {...ancestors, child.slot: resolved.inherited};
        }
        if (child.slot == slot) {
          add(element, resolved?.own ?? authored ?? const {});
          hasBinding = true;
        }
        if (child.slot == authoredSlot) {
          authoredSlot = null;
          authoredProps = null;
        }
      }
      element.visitChildElements((descendant) {
        if (collect(descendant, ancestors, authoredSlot, authoredProps)) {
          hasBinding = true;
        }
      });
      if (schemaPart && child.slot == slot) {
        // An explicit DOM binding may be rendered in a portal. Its local
        // placeholder is not a second element of the same authored part.
        if (!hasBinding && authoredProps != null) {
          add(element, authoredProps, wrapper: true);
        }
        // This declaration owns its physical bindings. An enclosing declaration
        // of the same slot still has a separate element and props.
        return false;
      }
      return hasBinding;
    }

    context.visitChildElements(
      (element) => collect(element, const {}, null, null),
    );
    return [for (final node in _inDocumentOrder(found)) ...found[node]!];
  }
}

List<web.HTMLElement> _inDocumentOrder(Map<web.HTMLElement, Object?> found) {
  final entries = found.keys.toList();
  if (entries.length < 2) return entries;
  bool contiguous = true;
  for (var index = 1; index < entries.length; index++) {
    if (entries[index - 1].nextElementSibling != entries[index]) {
      contiguous = false;
      break;
    }
  }
  if (contiguous) return entries;
  var parent = entries.first.parentNode;
  if (parent != null && entries.every((entry) => entry.parentNode == parent)) {
    final ordered = <web.HTMLElement>[];
    var budget = entries.length * 32;
    for (
      var node = parent.firstChild;
      node != null && budget-- > 0;
      node = node.nextSibling
    ) {
      if (found.containsKey(node)) ordered.add(node as web.HTMLElement);
      if (ordered.length == entries.length) return ordered;
    }
  } else if (entries.length >= 16) {
    // Limit the walk for sparse collections in a much larger document.
    while (parent != null &&
        !entries.every((entry) => parent!.contains(entry))) {
      parent = parent.parentNode;
    }
    if (parent != null) {
      final ordered = <web.HTMLElement>[];
      const showElements = 1;
      final walker = entries.first.ownerDocument!.createTreeWalker(
        parent,
        showElements,
      );
      var budget = entries.length * 32;
      for (
        web.Node? node = parent;
        node != null && budget-- > 0;
        node = walker.nextNode()
      ) {
        if (found.containsKey(node)) ordered.add(node as web.HTMLElement);
        if (ordered.length == entries.length) return ordered;
      }
    }
  }
  final positions = {
    for (final entry in entries) entry: DomObservationPosition.of(entry)!,
  };
  entries.sort((a, b) => positions[a]!.compareTo(positions[b]!));
  return entries;
}
