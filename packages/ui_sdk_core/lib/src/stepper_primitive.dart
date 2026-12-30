import 'observation.dart';
import 'primitive.dart';
import 'primitive_schema.dart';
import 'stepper.dart';

class SdkStepperOptions {
  const SdkStepperOptions({
    required StepperController this.controller,
    this.onFocus,
  }) : items = const [],
       value = null,
       defaultValue = null,
       controlled = false,
       orientation = StepperOrientation.horizontal,
       linear = true,
       loop = true,
       onValueChange = null;

  const SdkStepperOptions.declarative({
    required this.items,
    this.value,
    this.defaultValue,
    this.controlled = false,
    this.onValueChange,
    this.orientation = StepperOrientation.horizontal,
    this.linear = true,
    this.loop = true,
    this.onFocus,
  }) : controller = null;

  final StepperController? controller;
  final List<StepperItem> items;
  final String? value, defaultValue;

  /// Set this to control an explicitly null value (the implicit first step).
  final bool controlled;
  bool get isControlled => controlled || value != null;
  final StepperOrientation orientation;
  final bool linear, loop;
  final void Function(StepperChange)? onValueChange;
  final void Function(String)? onFocus;
}

typedef StepperItemState = ({
  StepperStatus status,
  bool disabled,
  StepperOrientation orientation,
  bool Function() press,
});
typedef StepperButtonState = ({bool disabled, bool Function() press});
typedef StepperParts = ({
  PrimitiveSlot<
    void,
    ({
      String? value,
      StepperOrientation orientation,
      bool hasNext,
      bool hasPrevious,
    })
  >
  root,
  PrimitiveSlot<void, StepperOrientation> list,
  PrimitiveSlot<String, StepperItemState> item,
  PrimitiveSlot<String, StepperItemState> trigger,
  PrimitiveSlot<String, StepperItemState> indicator,
  PrimitiveSlot<String, StepperItemState> separator,
  PrimitiveSlot<String, StepperItemState> title,
  PrimitiveSlot<String, StepperItemState> description,
  PrimitiveSlot<String, ({bool current, StepperOrientation orientation})> panel,
  PrimitiveSlot<void, StepperButtonState> next,
  PrimitiveSlot<void, StepperButtonState> previous,
});

class StepperApi {
  StepperApi._(this._context) {
    void Function()? detach;
    var focusRequest = 0;
    void sync() {
      if (focusRequest != controller.focusRequest) {
        focusRequest = controller.focusRequest;
        if (controller.tabStop case final key?) {
          _context.options.onFocus?.call(key);
        }
      }
      if (!_context.setState(controller.value)) _context.notifyListeners();
    }

    SdkStepperOptions? previous;
    void bind(SdkStepperOptions options) {
      final old = previous;
      previous = options;
      if (old == null ||
          old.controller != options.controller ||
          old.isControlled != options.isControlled ||
          old.orientation != options.orientation ||
          old.linear != options.linear ||
          old.loop != options.loop) {
        detach?.call();
        _controller =
            options.controller ??
            StepperController(
              items: options.items,
              controlled: options.isControlled,
              initial: options.isControlled
                  ? options.value
                  : old == null
                  ? options.defaultValue
                  : controller.value,
              linear: options.linear,
              loop: options.loop,
              orientation: options.orientation,
              onValueChange: (change) =>
                  _context.options.onValueChange?.call(change),
            );
        focusRequest = controller.focusRequest;
        detach = _context.listenTo(controller, sync);
        sync();
      } else if (options.controller == null) {
        controller.updateItems(options.items);
        if (options.isControlled) controller.syncValue(options.value);
      }
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() => detach?.call());
  }
  final PrimitiveContext<SdkStepperOptions, String?> _context;
  late StepperController _controller;
  StepperController get controller => _controller;
  String? get value => controller.value;
  void focus() {
    if (_context.mounted) controller.focus();
  }

  String? Function(String value)? _itemMark;

  /// Reads what a person must approve before an agent enters or leaves a step,
  /// by the renderer's marks. It counts beside [StepperItem.confirm].
  void bindItemConfirms(String? Function(String value) confirm) {
    if (_context.mounted) _itemMark = confirm;
  }

  /// The step an agent's step leaves and the one it enters, which can be the
  /// same when it names the one that shows.
  Set<String> _stepItems(AgentStep step) {
    final to = switch (step) {
      AgentStep(action: 'next') => controller.toward(1),
      AgentStep(action: 'previous') => controller.toward(-1),
      AgentStep(action: 'setValue', arguments: [final String key]) => key,
      // An undo to the start, which shows the first step.
      AgentStep(action: 'setValue', arguments: [null]) =>
        controller.items.firstOrNull?.value,
      _ => null,
    };
    return to == null ? const {} : {?controller.current, to};
  }

  /// An agent's step asks the step it enters and the one it leaves.
  Iterable<String?> _stepConfirms(AgentStep step) sync* {
    final changes = _stepItems(step);
    for (final item in controller.items) {
      if (!changes.contains(item.value)) continue;
      yield item.confirm;
      yield _itemMark?.call(item.value);
    }
  }

  bool setValue(String key) => _context.mounted && controller.setValue(key);
  bool next() => _context.mounted && controller.next();
  bool previous() => _context.mounted && controller.previous();
}

final stepperPrimitive =
    PrimitiveDefinition<SdkStepperOptions, String?, StepperApi, StepperParts>(
      name: 'stepper',
      schema: primitiveSchemas['stepper']!,
      initial: (options) => options.controller != null
          ? options.controller!.value
          : options.isControlled
          ? options.value
          : options.defaultValue,
      api: StepperApi._,
      observedKey: 'value',
      restore: (api, value) {
        final key = value ?? api.controller.items.firstOrNull?.value;
        return key != null && api.setValue(key);
      },
      agentActions: (_, api) => {
        'next': (args) => args.isEmpty && api.next(),
        'previous': (args) => args.isEmpty && api.previous(),
        'setValue': (args) =>
            args.length == 1 &&
            args.first is String &&
            api.setValue(args.first as String),
      },
      agentStepConfirms: (api, step) => api._stepConfirms(step),
      agentStepItems: (api, step) => api._stepItems(step),
      parts: (context, api) {
        StepperController read() => api.controller;
        final item = PrimitiveSlot<String, StepperItemState>(
          (key) => (
            status: read().status(key),
            disabled: !read().reachable(key),
            orientation: read().orientation,
            press: () =>
                context.mounted &&
                read().setValue(key, reason: StepperReason.itemPress),
          ),
        );
        return (
          root: PrimitiveSlot(
            (_) => (
              value: read().value,
              orientation: read().orientation,
              hasNext: read().hasNext,
              hasPrevious: read().hasPrevious,
            ),
          ),
          list: PrimitiveSlot((_) => read().orientation),
          item: item,
          trigger: item,
          indicator: item,
          separator: item,
          title: item,
          description: item,
          panel: PrimitiveSlot(
            (key) => (
              current: read().current == key,
              orientation: read().orientation,
            ),
          ),
          next: PrimitiveSlot(
            (_) => (
              disabled: !read().hasNext,
              press: () =>
                  context.mounted &&
                  read().next(reason: StepperReason.nextPress),
            ),
          ),
          previous: PrimitiveSlot(
            (_) => (
              disabled: !read().hasPrevious,
              press: () =>
                  context.mounted &&
                  read().previous(reason: StepperReason.previousPress),
            ),
          ),
        );
      },
    );
