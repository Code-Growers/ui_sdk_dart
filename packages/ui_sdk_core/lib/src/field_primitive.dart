import 'dart:async';

import 'field.dart';
import 'primitive.dart';
import 'primitive_schema.dart';
import 'text_input.dart';

class SdkFieldOptions {
  const SdkFieldOptions({
    required this.id,
    this.name,
    this.disabled = false,
    this.required = false,
    this.invalid,
    this.describedBy,
  });

  /// The control's id. Labels, descriptions and errors derive theirs from it.
  final String id;
  final String? name;
  final bool disabled, required;

  /// Overrides the validity the control reports.
  final bool? invalid;

  /// Extra ids that describe the control.
  final String? describedBy;
}

/// The validation the control last reported.
typedef FieldValidation = ({
  String message,
  bool revealed,
  Set<FieldValidity> flags,
});

/// Identifies a description or error part. An error with a [match] shows only
/// for that failure; [visible] forces it either way.
class FieldPartProps {
  const FieldPartProps({this.id, this.match, this.visible});
  final String? id;
  final FieldValidity? match;
  final bool? visible;
}

/// Overrides the control's id and accessible name and adds description ids.
class FieldControlProps {
  const FieldControlProps({this.id, this.describedBy, this.label});
  final String? id, describedBy, label;
}

typedef FieldRootState = ({
  bool disabled,
  bool required,
  bool invalid,
  bool valid,
  bool focused,
  void Function(bool focused) setFocused,
});
typedef FieldLabelState = ({String id, String controlId});
typedef FieldTextState = ({String id, bool visible, String message});

/// The control reports its native validity through [reveal] when the browser
/// rejects it, [update] after each edit and [reset] when its form resets.
typedef FieldControlState = ({
  String id,
  String? name,
  bool disabled,
  bool required,
  bool invalid,
  String? describedBy,
  String? label,
  String? labelledBy,
  void Function(String message, Set<FieldValidity> flags) reveal,
  void Function(String message, Set<FieldValidity> flags) update,
  void Function() reset,
});

typedef FieldParts = ({
  PrimitiveSlot<void, FieldRootState> root,
  PrimitiveSlot<void, FieldLabelState> label,
  PrimitiveSlot<FieldPartProps?, FieldTextState> description,
  PrimitiveSlot<FieldPartProps?, FieldTextState> error,
  PrimitiveSlot<FieldControlProps?, FieldControlState> control,
});

class _Registered {
  _Registered(this.id, this.match, this.visible);
  String id;
  FieldValidity? match;
  bool? visible;
}

FieldValidity? _match(Object? value) => switch (value) {
  final FieldValidity match => match,
  final String name =>
    FieldValidity.values.where((v) => v.name == name).firstOrNull,
  _ => null,
};

// A `match` of true shows the error always, and false never.
bool? _visible(Object? visible, Object? match) => switch ((visible, match)) {
  (final bool visible, _) => visible,
  (_, final bool match) => match,
  _ => null,
};

/// What a field part rendered outside a field shows: no field disables,
/// requires or invalidates it.
const FieldOutsideState fieldOutsideState = (
  disabled: false,
  required: false,
  focused: false,
  invalid: false,
  valid: false,
  message: '',
);
typedef FieldOutsideState = ({
  bool disabled,
  bool required,
  bool focused,
  bool invalid,
  bool valid,
  String message,
});

/// The slots a field part outside a field renders as.
enum FieldOutsideSlot { label, description, error, control }

/// A field part outside a field writes only its slot, so styles that select
/// a part still match it.
Map<String, String> fieldOutsideAttrs(FieldOutsideSlot slot) => {
  'data-slot': 'field-${slot.name}',
};

/// No validation decides an error outside a field, so only forcing it
/// visible shows it.
bool fieldOutsideErrorShown(FieldPartProps props) => props.visible == true;

class FieldApi {
  FieldApi._(this._context) : _external = _context.options.invalid != null {
    // Passing `invalid`, or no longer passing it, starts the control's own
    // validation over.
    _context.onOptions((options) {
      final external = options.invalid != null;
      if (external == _external) return;
      _external = external;
      final current = validation;
      if (current.revealed) {
        _context.setState((
          message: current.message,
          revealed: false,
          flags: current.flags,
        ));
      }
    });
  }
  final PrimitiveContext<SdkFieldOptions, FieldValidation> _context;
  bool _external;
  final _descriptions = <_Registered>[];
  final _errors = <_Registered>[];
  final _controls = <Object, String?>{};
  bool _focused = false;

  SdkFieldOptions get options => _context.options;
  String get id => options.id;
  String get controlId => _controls.values.lastOrNull ?? id;
  FieldValidation get validation => _context.state;
  bool get disabled => options.disabled || _context.formDisabled;
  bool get invalid =>
      options.invalid ?? (validation.revealed && validation.message.isNotEmpty);
  bool get focused => _focused;

  bool _shows(_Registered error) =>
      FieldErrorMessage(
        error.id,
        '',
        match: error.match,
        visible: error.visible,
      ).shows(
        invalid: invalid,
        disabled: disabled,
        external: options.invalid != null,
        flags: validation.flags,
      );

  /// Whether a mounted error part shows now. A renderer then replaces the
  /// platform's own validation message with it and focuses the control.
  bool get showsError => _errors.any(_shows);

  String? get describedBy {
    final ids = {
      ...?options.describedBy?.split(RegExp(r'\s+')).where((s) => s.isNotEmpty),
      for (final d in _descriptions) d.id,
      for (final e in _errors)
        if (_shows(e)) e.id,
    };
    return ids.isEmpty ? null : ids.join(' ');
  }

  /// Whether focus is within the field.
  void setFocused(bool focused) {
    if (!_context.mounted || _focused == focused) return;
    _focused = focused;
    _context.notifyListeners();
  }

  void reveal(String message, Set<FieldValidity> flags) {
    if (_context.mounted) {
      _context.setState((message: message, revealed: true, flags: flags));
    }
  }

  void update(String message, Set<FieldValidity> flags) {
    final current = validation;
    if (!_context.mounted ||
        current.message == message &&
            current.flags.length == flags.length &&
            current.flags.containsAll(flags)) {
      return;
    }
    _context.setState((
      message: message,
      revealed: current.revealed,
      flags: flags,
    ));
  }

  void reset() {
    if (_context.mounted && validation.revealed) {
      _context.setState((message: '', revealed: false, flags: const {}));
    }
  }

  PrimitivePartBinding _register(
    List<_Registered> list,
    Map<String, Object?> props,
    String fallback,
  ) {
    void notify() {
      if (_context.mounted) _context.notifyListeners();
    }

    final entry = _Registered(
      props['id'] as String? ?? fallback,
      _match(props['match']),
      _visible(props['visible'], props['match']),
    );
    list.add(entry);
    scheduleMicrotask(notify);
    var bound = true;
    return (
      update: (props) {
        final id = props['id'] as String? ?? fallback;
        final match = _match(props['match']);
        final visible = _visible(props['visible'], props['match']);
        if (id == entry.id &&
            match == entry.match &&
            visible == entry.visible) {
          return;
        }
        entry
          ..id = id
          ..match = match
          ..visible = visible;
        scheduleMicrotask(notify);
      },
      dispose: () {
        if (!bound) return;
        bound = false;
        list.remove(entry);
        scheduleMicrotask(notify);
      },
    );
  }

  FieldTextState _text(FieldPartProps? props, String fallback, bool error) {
    final id = props?.id ?? fallback;
    return (
      id: id,
      message: validation.message,
      visible: !error || _shows(_Registered(id, props?.match, props?.visible)),
    );
  }

  PrimitivePartBinding _bindControl(Map<String, Object?> props) {
    final control = Object();
    void changed() => scheduleMicrotask(() {
      if (_context.mounted) _context.notifyListeners();
    });
    _controls[control] = props['id'] as String?;
    changed();
    return (
      update: (next) {
        final id = next['id'] as String?;
        if (_controls[control] == id) return;
        _controls[control] = id;
        changed();
      },
      dispose: () {
        _controls.remove(control);
        changed();
      },
    );
  }
}

final fieldPrimitive =
    PrimitiveDefinition<SdkFieldOptions, FieldValidation, FieldApi, FieldParts>(
      name: 'field',
      schema: primitiveSchemas['field']!,
      initial: (_) => (message: '', revealed: false, flags: const {}),
      api: FieldApi._,
      bindings: (api) => {
        'control': api._bindControl,
        'description': (props) =>
            api._register(api._descriptions, props, '${api.id}-description'),
        'error': (props) =>
            api._register(api._errors, props, '${api.id}-error'),
      },
      parts: (context, api) => (
        root: PrimitiveSlot<void, FieldRootState>(
          (_) => (
            disabled: api.disabled,
            required: api.options.required,
            invalid: api.invalid,
            valid:
                api.options.invalid == null &&
                api.validation.revealed &&
                !api.invalid,
            focused: api.focused,
            setFocused: api.setFocused,
          ),
        ),
        label: PrimitiveSlot<void, FieldLabelState>(
          (_) => (id: '${api.id}-label', controlId: api.controlId),
        ),
        description: PrimitiveSlot<FieldPartProps?, FieldTextState>(
          (props) => api._text(props, '${api.id}-description', false),
        ),
        error: PrimitiveSlot<FieldPartProps?, FieldTextState>(
          (props) => api._text(props, '${api.id}-error', true),
        ),
        control: PrimitiveSlot<FieldControlProps?, FieldControlState>(
          (props) => (
            id: props?.id ?? api.controlId,
            name: api.options.name,
            disabled: api.disabled,
            required: api.options.required,
            invalid: api.invalid,
            describedBy: _descriptionIds([props?.describedBy, api.describedBy]),
            label: props?.label,
            labelledBy: props?.label?.trim().isNotEmpty == true
                ? null
                : '${api.id}-label',
            reveal: api.reveal,
            update: api.update,
            reset: api.reset,
          ),
        ),
      ),
    );

String? _descriptionIds(Iterable<String?> values) {
  final ids = {
    for (final value in values.nonNulls)
      ...value.split(RegExp(r'\s+')).where((id) => id.isNotEmpty),
  };
  return ids.isEmpty ? null : ids.join(' ');
}

class SdkFieldSetOptions {
  const SdkFieldSetOptions({required this.id, this.disabled = false});
  final String id;
  final bool disabled;
}

typedef FieldSetState = ({
  String id,
  bool disabled,
  String labelledBy,
  String? describedBy,
});
typedef FieldSetParts = ({
  PrimitiveSlot<void, FieldSetState> set,
  PrimitiveSlot<FieldPartProps?, ({String id})> legend,
  PrimitiveSlot<FieldPartProps?, ({String id})> description,
});

class FieldSetApi {
  FieldSetApi._(this._context);
  final PrimitiveContext<SdkFieldSetOptions, SdkFieldSetOptions> _context;
  final _legends = <_Registered>[], _descriptions = <_Registered>[];
  String get id => _context.options.id;

  /// Disabled by its own option or by an enclosing field set.
  bool get disabled => _context.options.disabled || _context.formDisabled;

  PrimitivePartBinding _register(
    List<_Registered> list,
    Map<String, Object?> props,
    String fallback,
  ) {
    void notify() {
      if (_context.mounted) _context.notifyListeners();
    }

    final entry = _Registered(props['id'] as String? ?? fallback, null, null);
    list.add(entry);
    scheduleMicrotask(notify);
    var bound = true;
    return (
      update: (props) {
        final id = props['id'] as String? ?? fallback;
        if (id == entry.id) return;
        entry.id = id;
        scheduleMicrotask(notify);
      },
      dispose: () {
        if (!bound) return;
        bound = false;
        list.remove(entry);
        scheduleMicrotask(notify);
      },
    );
  }
}

final fieldSetPrimitive =
    PrimitiveDefinition<
      SdkFieldSetOptions,
      SdkFieldSetOptions,
      FieldSetApi,
      FieldSetParts
    >(
      name: 'field-set',
      schema: primitiveSchemas['fieldSet']!,
      initial: (options) => options,
      sync: (options, _) => options,
      api: FieldSetApi._,
      bindings: (api) => {
        'legend': (props) =>
            api._register(api._legends, props, '${api.id}-legend'),
        'description': (props) =>
            api._register(api._descriptions, props, '${api.id}-description'),
      },
      parts: (_, api) => (
        set: PrimitiveSlot<void, FieldSetState>(
          (_) => (
            id: api.id,
            disabled: api.disabled,
            // A legend with an author's id names the set by that id alone.
            labelledBy: api._legends.isEmpty
                ? '${api.id}-legend'
                : {for (final legend in api._legends) legend.id}.join(' '),
            describedBy: api._descriptions.isEmpty
                ? null
                : {for (final d in api._descriptions) d.id}.join(' '),
          ),
        ),
        legend: PrimitiveSlot<FieldPartProps?, ({String id})>(
          (props) => (id: props?.id ?? '${api.id}-legend'),
        ),
        description: PrimitiveSlot<FieldPartProps?, ({String id})>(
          (props) => (id: props?.id ?? '${api.id}-description'),
        ),
      ),
    );

typedef FieldGroupParts = ({PrimitiveSlot<void, ({bool disabled})> group});
final fieldGroupPrimitive =
    PrimitiveDefinition<
      void,
      void,
      PrimitiveContext<void, void>,
      FieldGroupParts
    >(
      name: 'field-group',
      schema: primitiveSchemas['fieldGroup']!,
      initial: (_) {},
      api: (context) => context,
      parts: (context, _) => (
        group: PrimitiveSlot<void, ({bool disabled})>(
          (_) => (disabled: context.formDisabled),
        ),
      ),
    );

/// Labels the control with [controlId].
class SdkLabelOptions {
  const SdkLabelOptions({this.id, this.controlId});
  final String? id, controlId;
}

typedef LabelParts = ({
  PrimitiveSlot<void, ({String? id, String? controlId})> root,
});

class LabelApi {
  LabelApi._(this._context);
  final PrimitiveContext<SdkLabelOptions, SdkLabelOptions> _context;
  void Function(String controlId)? _focus;

  /// Focuses the labelled control when the label is pressed.
  void bindFocusHandler(void Function(String controlId) focus) =>
      _focus = focus;

  void press() {
    if (_context.options.controlId case final id? when _context.mounted) {
      _focus?.call(id);
    }
  }
}

final labelPrimitive =
    PrimitiveDefinition<SdkLabelOptions, SdkLabelOptions, LabelApi, LabelParts>(
      name: 'label',
      schema: primitiveSchemas['label']!,
      initial: (options) => options,
      sync: (options, _) => options,
      api: LabelApi._,
      parts: (context, _) => (
        root: PrimitiveSlot<void, ({String? id, String? controlId})>(
          (_) => (id: context.state.id, controlId: context.state.controlId),
        ),
      ),
    );

/// Groups an input with a clear button that empties [controller].
class SdkInputGroupOptions {
  const SdkInputGroupOptions({required this.controller, this.disabled = false});
  final InputController controller;
  final bool disabled;
}

typedef InputGroupClearState = ({
  bool visible,
  bool disabled,
  void Function() press,
});
typedef InputGroupParts = ({
  PrimitiveSlot<void, ({bool filled, bool disabled})> group,
  PrimitiveSlot<void, InputGroupClearState> clear,
});

class InputGroupApi {
  InputGroupApi._(this._context) {
    void Function()? detach;
    void bind(SdkInputGroupOptions options) {
      detach?.call();
      detach = _context.listenTo(options.controller, _context.notifyListeners);
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() => detach?.call());
  }

  final PrimitiveContext<SdkInputGroupOptions, SdkInputGroupOptions> _context;
  void Function()? _focus;
  InputController get controller => _context.options.controller;
  bool get disabled => _context.options.disabled || _context.formDisabled;

  /// Returns focus to the input after a clear.
  void bindFocusHandler(void Function() focus) => _focus = focus;

  void clear() {
    if (!_context.mounted || disabled) return;
    controller.clear();
    _focus?.call();
  }
}

final inputGroupPrimitive =
    PrimitiveDefinition<
      SdkInputGroupOptions,
      SdkInputGroupOptions,
      InputGroupApi,
      InputGroupParts
    >(
      name: 'input-group',
      schema: primitiveSchemas['inputGroup']!,
      initial: (options) => options,
      sync: (options, _) => options,
      api: InputGroupApi._,
      parts: (_, api) => (
        group: PrimitiveSlot<void, ({bool filled, bool disabled})>(
          (_) => (filled: api.controller.filled, disabled: api.disabled),
        ),
        clear: PrimitiveSlot<void, InputGroupClearState>(
          (_) => (
            visible: api.controller.filled && !api.disabled,
            disabled: api.disabled,
            press: api.clear,
          ),
        ),
      ),
    );
