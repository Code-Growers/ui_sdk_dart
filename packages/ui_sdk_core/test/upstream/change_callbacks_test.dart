import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

// Ported from upstream packages/core/test/change-callbacks.test.ts. Rows the
// renderer controllers already cover are cited in docs/parity/infra.md.

typedef _Pair = ({int value, int other});

class _PairOptions {
  const _PairOptions({this.onValueChange});
  final void Function(ValueChange<int, String>)? onValueChange;
}

class _PairApi {
  _PairApi(this._context);
  final PrimitiveContext<_PairOptions, _Pair> _context;
  bool set(int value) => _context.changeField(
    (state) => state.value,
    (state, value) => (value: value, other: state.other),
    value,
    'imperative',
    onChange: _context.options.onValueChange,
  );
  bool setOther(int other) => _context.changeField(
    (state) => state.other,
    (state, other) => (value: state.value, other: other),
    other,
    'imperative',
  );
}

final _pair = PrimitiveDefinition<_PairOptions, _Pair, _PairApi, void>(
  name: 'pair',
  initial: (_) => (value: 0, other: 0),
  api: _PairApi.new,
  parts: (_, _) {},
);

void main() {
  test(
    'a change inside on<Key>Change to another key leaves the outer change in place',
    () {
      late PrimitiveInstance<_PairOptions, _Pair, _PairApi, void> instance;
      instance = _pair.create(
        _PairOptions(
          onValueChange: (change) => instance.api.setOther(change.value * 2),
        ),
      );
      addTearDown(instance.dispose);
      expect(instance.api.set(3), isTrue);
      expect(instance.context.state, (value: 3, other: 6));
    },
  );

  test('a change inside on<Key>Change to the same key stands over it', () {
    late PrimitiveInstance<_PairOptions, _Pair, _PairApi, void> instance;
    final seen = <int>[];
    instance = _pair.create(
      _PairOptions(
        onValueChange: (change) {
          seen.add(change.value);
          if (change.value == 1) instance.api.set(5);
        },
      ),
    );
    addTearDown(instance.dispose);
    instance.api.set(1);
    expect(seen, [1, 5]);
    expect(instance.context.state, (value: 5, other: 0));
  });
}
