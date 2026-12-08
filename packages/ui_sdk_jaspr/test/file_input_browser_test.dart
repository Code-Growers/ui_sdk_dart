@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('a text paste with a screenshot stays with the editor', (
    tester,
  ) async {
    final c = BrowserFileInputController();
    tester.pumpComponent(
      div([
        textarea(id: 'paste-editor', []),
        SdkFileInput(
          id: 'attachment',
          label: 'Attachment',
          controller: c,
          pasteTarget: 'document',
        ),
      ]),
    );
    await pumpEventQueue();
    final editor = web.document.getElementById('paste-editor')!;
    bool paste(String text, String html) {
      final transfer = web.DataTransfer()
        ..items.add(web.File(['image'.toJS].toJS, 'clipboard.png'))
        ..setData('text/plain', text)
        ..setData('text/html', html);
      final event = web.ClipboardEvent(
        'paste',
        web.ClipboardEventInit(
          bubbles: true,
          cancelable: true,
          clipboardData: transfer,
        ),
      );
      editor.dispatchEvent(event);
      return event.defaultPrevented;
    }

    expect(paste('A1', '<table><tr><td>A1</td></tr></table>'), isFalse);
    expect(c.value, isEmpty);
    expect(
      paste(
        'https://example.test/image.png',
        '<html><body><img src="x"></body></html>',
      ),
      isTrue,
    );
    expect(c.value.single.name, 'clipboard.png');
  });

  testClient('a selector-scoped drop accepts only the designated branch', (
    tester,
  ) async {
    final c = BrowserFileInputController();
    tester.pumpComponent(
      div([
        div(id: 'allowed-drop', [span(id: 'descendant', [])]),
        div(id: 'other-drop', []),
        SdkFileInput(
          id: 'attachment',
          label: 'Attachment',
          controller: c,
          dropTarget: '#allowed-drop',
        ),
      ]),
    );
    await pumpEventQueue();
    void drop(String id, String name) {
      final data = web.DataTransfer()
        ..items.add(web.File(['text'.toJS].toJS, name));
      web.document
          .getElementById(id)!
          .dispatchEvent(
            web.DragEvent(
              'drop',
              web.DragEventInit(
                bubbles: true,
                cancelable: true,
                dataTransfer: data,
              ),
            ),
          );
    }

    drop('other-drop', 'outside.txt');
    expect(c.value, isEmpty);
    drop('descendant', 'inside.txt');
    expect(c.value.single.name, 'inside.txt');
  });

  testClient(
    'a document zone takes external drops, honors a local zone and pastes only in the named target',
    (tester) async {
      final page = FileInputController<web.File>(multiple: true),
          local = FileInputController<web.File>();
      tester.pumpComponent(
        div([
          SdkFileInput(
            controller: page,
            id: 'all',
            label: 'All',
            documentDrop: true,
            pasteTarget: '#message',
          ),
          SdkFileInput(controller: local, id: 'local', label: 'Local'),
          div(id: 'message', []),
        ]),
      );
      await pumpEventQueue();
      web.DataTransfer transfer(String name) =>
          web.DataTransfer()..items.add(web.File(['text'.toJS].toJS, name));
      web.DragEvent drop(String name) => web.DragEvent(
        'drop',
        web.DragEventInit(
          bubbles: true,
          cancelable: true,
          dataTransfer: transfer(name),
        ),
      );
      web.ClipboardEvent paste(String name) {
        final event = web.ClipboardEvent(
          'paste',
          web.ClipboardEventInit(
            bubbles: true,
            cancelable: true,
            clipboardData: transfer(name),
          ),
        );
        // Firefox creates a fresh transfer for a synthetic clipboard event.
        if (event.clipboardData?.items.length == 0) {
          event.clipboardData!.items.add(web.File(['text'.toJS].toJS, name));
        }
        expect(event.clipboardData?.files.length, 1);
        return event;
      }

      web.document.body!.dispatchEvent(drop('outside.txt'));
      web.document
          .getElementById('local-trigger')!
          .dispatchEvent(drop('local.txt'));
      web.document.body!.dispatchEvent(paste('ignored.txt'));
      web.document
          .getElementById('message')!
          .dispatchEvent(paste('pasted.txt'));
      expect(page.value.map((f) => f.name), ['outside.txt', 'pasted.txt']);
      expect(local.value.single.name, 'local.txt');
    },
  );
}
