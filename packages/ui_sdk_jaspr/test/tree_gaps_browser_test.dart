@TestOn('browser')
library;

import 'dart:async';

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

// Port of upstream tree.test.ts "with `activation: "automatic"`, the child of
// a loading branch is selected inside a shadow root too".
void main() {
  testClient(
    'with `activation: "automatic"`, the child of a loading branch is selected inside a shadow root too',
    (tester) async {
      final result = Completer<List<TreeItem>>();
      final tree = TreeController(
        [TreeItem('remote', 'Remote', children: [])],
        automatic: true,
        loadChildren: (_, _) => result.future,
      );
      tester.pumpComponent(
        SdkTree(id: 'lazy', label: 'Files', controller: tree),
      );
      await pumpEventQueue();
      final root = web.document.getElementById('lazy')!;
      final host = web.document.createElement('div');
      web.document.body!.append(host);
      addTearDown(() => host.remove());
      final shadow = host.attachShadow(web.ShadowRootInit(mode: 'open'));
      shadow.append(root);
      final remote = shadow.getElementById('lazy-remote')! as web.HTMLElement;
      remote.focus();
      expect(shadow.activeElement, remote);
      void right() => remote.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(
            key: 'ArrowRight',
            bubbles: true,
            cancelable: true,
          ),
        ),
      );
      right();
      right();
      expect(tree.loading('remote'), true);
      result.complete([TreeItem('child', 'Child')]);
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(tree.selected, ['child']);
      expect(shadow.activeElement, shadow.getElementById('lazy-child'));
    },
  );
}
