@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

late _GroupState _group;
late ResizableApi _api;

class _Group extends StatefulComponent {
  const _Group();
  @override
  State<_Group> createState() => _GroupState();
}

class _GroupState extends State<_Group> {
  int width = 510;
  String minSize = '100px';

  void grow() => setState(() {
    width = 1010;
    minSize = '300px';
  });

  @override
  void initState() {
    super.initState();
    _group = this;
  }

  @override
  Component build(BuildContext context) => div(
    attributes: {'style': 'width:${width}px'},
    [
      SdkPrimitive(
        definition: resizablePrimitive,
        options: const SdkResizableOptions.declarative(),
        builder: (instance) {
          _api = instance.api;
          final parts = instance.parts;
          Component panel(String id, Map<String, Object?> props) {
            final view = parts.panel.resolve(ResizablePanelProps(id));
            return SdkPrimitivePart(
              slot: 'panel',
              properties: {'id': id, ...props},
              builder: (_) => div(
                id: id,
                attributes: {
                  'style': view.size == null
                      ? 'flex:1 1 0px'
                      : 'flex:${view.size} 1 0px;min-width:0',
                },
                [Component.text(id)],
              ),
            );
          }

          return SdkDomPart(
            slot: 'root',
            tag: 'div',
            attributes: const {'style': 'display:flex'},
            children: [
              panel('a', {'defaultSize': 40, 'minSize': minSize}),
              SdkDomPart(
                slot: 'handle',
                tag: 'div',
                attributes: const {
                  'role': 'separator',
                  'style': 'flex:0 0 10px',
                },
              ),
              panel('b', const {}),
            ],
          );
        },
      ),
    ],
  );
}

// Port of upstream resizable-props.test.ts "a group that grows as a panel's
// pixel minimum changes fits the new minimum to the new size", on a rendered
// group whose width and pixel minimum change in one render.
void main() {
  testClient(
    "a group that grows as a panel's pixel minimum changes fits the new minimum to the new size",
    (tester) async {
      tester.pumpComponent(const _Group());
      await _until(() => _api.controller?.hasLayout ?? false);
      await _until(
        () =>
            web.document.getElementById('a')!.getBoundingClientRect().width ==
            200,
      );
      expect(_api.controller!.layout, [40, 60]);
      _group.grow();
      await _until(
        () =>
            web.document.getElementById('a')!.getBoundingClientRect().width ==
            400,
      );
      expect(_api.controller!.layout, [40, 60]);
      expect(_api.controller!.bounds(0).min, 30);
    },
  );
}
