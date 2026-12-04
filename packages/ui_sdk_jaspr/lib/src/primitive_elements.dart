part of 'primitive.dart';

typedef BoundDomPart = ({
  web.HTMLElement el,
  String key,
  Map<String, Object?> props,
});
final _elementReaders = Expando<List<BoundDomPart> Function(String)>();

/// Returns the connected elements of one slot in document order. The returned
/// keys and props belong to this primitive, including parts rendered in portals.
List<BoundDomPart> elements<O, S>(
  PrimitiveContext<O, S> context,
  String slot,
) => _elementReaders[context]?.call(slot) ?? const [];

extension<O, S, A, P> on _PrimitiveState<O, S, A, P> {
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
    instance.resolveRenderedSecret = () {
      final root = elements(instance.context, 'group').firstOrNull?.el;
      return root != null && observationSecret(root);
    };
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
    List<BoundDomPart> items() {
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
            byElement[el] = (el: el, key: id, props: const {});
          }
        }
      }
      return [for (final el in _inDocumentOrder(byElement)) byElement[el]!];
    }

    api.bindItemOrder(() => items().map((part) => part.key));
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

    api.bindFocusHandler(() => elements(owner, 'root').firstOrNull?.el.focus());
    api.bindPressHandler(() {
      native();
      final el = input();
      for (final name in ['input', 'change']) {
        el?.dispatchEvent(web.Event(name, web.EventInit(bubbles: true)));
      }
    });
    void changed() => context.binding.addPostFrameCallback(native);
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
    owner.onDispose(
      () => web.document.removeEventListener('reset', reset, true.toJS),
    );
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
      return SliderTravel(
        start: api.vertical ? box.top : box.left,
        extent: api.vertical ? box.height : box.width,
        vertical: api.vertical,
        rtl: web.window.getComputedStyle(control).direction == 'rtl',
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
    final owner = instance.context;
    web.HTMLElement? tab(String value) => elements(
      owner,
      'tab',
    ).where((part) => part.key == value).firstOrNull?.el;
    api.bindItemOrder(() => elements(owner, 'tab').map((part) => part.key));
    api.bindFocusHandler((value) => tab(value)?.focus());
    api.bindItemLabels((value) {
      final el = tab(value);
      if (el == null) return null;
      final label = nativeAccessibleName(el);
      return label.isEmpty ? null : label;
    });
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
    }

    api.bindItemOrder(() => elements(owner, items).map((part) => part.key));
    api.bindFocusHandler((value) => radio(value)?.focus());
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
    });
    _bindRenderedRoot(slot: api.groupSlot);
  }

  void _bindCalendar(CalendarApi api) {
    final owner = instance.context;
    bool focusDay() {
      final key = isoDay(api.controller.focused);
      for (final part in elements(owner, 'day')) {
        if (part.key != key ||
            composedClosest(part.el, '[inert], [hidden]') != null ||
            part.el.getClientRects().length == 0)
          continue;
        part.el.focus();
        return true;
      }
      return false;
    }

    var pending = false;
    // Focus moves after the calendar renders the new day, which may be in
    // another month.
    api.bindFocusHandler((_) {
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
    );
    var order = <String>[];
    var notifyPending = false;
    _bindRenderedRoot(
      onItems: (entries) {
        final next = entries.map((entry) => entry.key).toList();
        if (next.length == order.length &&
            next.indexed.every((entry) => order[entry.$1] == entry.$2))
          return;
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
      final child = element.component;
      if (child is SdkPrimitive) return null;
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
      if (node == null || !node.isConnected || !node.isA<web.HTMLElement>())
        return;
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
        if (resolved != null)
          ancestors = {...ancestors, child.slot: resolved.inherited};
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
        if (collect(descendant, ancestors, authoredSlot, authoredProps))
          hasBinding = true;
      });
      if (schemaPart && child.slot == slot) {
        // An explicit DOM binding may be rendered in a portal. Its local
        // placeholder is not a second element of the same authored part.
        if (!hasBinding && authoredProps != null)
          add(element, authoredProps, wrapper: true);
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
