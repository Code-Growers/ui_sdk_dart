import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

class _Trigger extends StatelessWidget {
  const _Trigger();
  @override
  Widget build(BuildContext context) {
    final root = togglePrimitive.of(context).parts.root.resolve(null);
    return GestureDetector(
      onTap: root.press,
      child: Text(root.pressed ? 'on' : 'off'),
    );
  }
}

void main() {
  testWidgets(
    'separately composed slot props follow nearest groups and explicit overrides',
    (tester) async {
      final def = PrimitiveDefinition<int, int, int, int>(
        name: 'select',
        initial: (o) => o,
        api: (ctx) => 0,
        parts: (ctx, api) => 0,
      );
      SdkPrimitivePart part(String id, {bool override = false}) =>
          SdkPrimitivePart(
            slot: 'group',
            attributes: {'id': id},
            builder: (_) => SdkPrimitivePart(
              slot: 'group-label',
              properties: {if (override) 'group': 'override'},
              builder: (props) => Text('${props['group']}'),
            ),
          );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkPrimitive(
            definition: def,
            options: 0,
            builder: (_) =>
                Column(children: [part('a'), part('b', override: true)]),
          ),
        ),
      );
      expect(find.text('a'), findsOneWidget);
      expect(find.text('override'), findsOneWidget);
    },
  );
  testWidgets(
    'custom primitive retains internal state and accepts new owner options',
    (tester) async {
      Widget view(ToggleOptions options) => Directionality(
        textDirection: TextDirection.ltr,
        child: SdkPrimitive(
          definition: togglePrimitive,
          options: options,
          builder: (_) => const _Trigger(),
        ),
      );
      await tester.pumpWidget(view(const ToggleOptions()));
      await tester.tap(find.text('off'));
      await tester.pump();
      expect(find.text('on'), findsOneWidget);
      await tester.pumpWidget(view(const ToggleOptions()));
      expect(find.text('on'), findsOneWidget);
      await tester.pumpWidget(view(const ToggleOptions(pressed: false)));
      expect(find.text('off'), findsOneWidget);
      await tester.tap(find.text('off'));
      await tester.pump();
      expect(find.text('off'), findsOneWidget);
    },
  );
}
