import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('authored resizable panels lay out and resize by key', (
    tester,
  ) async {
    final handleNode = FocusNode();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 410,
              height: 50,
              child: SdkPrimitive(
                definition: resizablePrimitive,
                options: const SdkResizableOptions.declarative(),
                builder: (instance) {
                  final parts = instance.parts;
                  Widget panel(ResizablePanelProps props) {
                    final view = parts.panel.resolve(props);
                    return Expanded(
                      flex: ((view.size ?? 50) * 100).round(),
                      child: SdkPrimitivePart(
                        slot: 'panel',
                        properties: {
                          'id': props.id,
                          if (props.defaultSize case final size?)
                            'defaultSize': size,
                        },
                        builder: (_) => SizedBox.expand(
                          key: ValueKey(props.id),
                          child: Text(props.id),
                        ),
                      ),
                    );
                  }

                  return SdkPrimitivePart(
                    slot: 'root',
                    builder: (_) => Row(
                      children: [
                        panel(
                          const ResizablePanelProps(
                            'nav',
                            defaultSize: PanelSize(25),
                          ),
                        ),
                        SdkPrimitivePart(
                          slot: 'handle',
                          builder: (_) => Focus(
                            focusNode: handleNode,
                            onKeyEvent: (_, event) {
                              final handle = parts.handle.resolve(0);
                              if (event is KeyUpEvent) {
                                handle.end();
                                return KeyEventResult.ignored;
                              }
                              return event.logicalKey ==
                                          LogicalKeyboardKey.arrowRight &&
                                      handle.key('ArrowRight')
                                  ? KeyEventResult.handled
                                  : KeyEventResult.ignored;
                            },
                            child: const SizedBox(width: 10),
                          ),
                        ),
                        panel(const ResizablePanelProps('main')),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    double width() => tester.getSize(find.byKey(const ValueKey('nav'))).width;
    expect(width(), closeTo(100, 0.5));
    handleNode.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(width(), closeTo(104, 0.5));
  });
}
