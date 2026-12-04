@TestOn('browser')
library;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

const _pixel =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  testClient('an authored avatar follows its image part', (tester) async {
    late void Function(void Function()) update;
    var src = _pixel;
    tester.pumpComponent(
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return SdkPrimitive(
            definition: avatarPrimitive,
            options: const SdkAvatarOptions(),
            builder: (instance) {
              final parts = instance.parts;
              final image = parts.image.resolve(null);
              return SdkDomPart(
                slot: 'root',
                tag: 'span',
                id: 'avatar',
                attributes: {'data-status': image.status.name},
                children: [
                  SdkDomPart(
                    slot: 'image',
                    tag: 'img',
                    attributes: {
                      'src': src,
                      'alt': 'Ada',
                      if (!image.visible) 'hidden': '',
                    },
                  ),
                  if (parts.fallback.resolve(null).visible)
                    SdkDomPart(
                      slot: 'fallback',
                      tag: 'span',
                      id: 'fallback',
                      children: [Component.text('AL')],
                    ),
                ],
              );
            },
          );
        },
      ),
    );
    final avatar = web.document.getElementById('avatar') as web.HTMLElement;
    await _until(() => avatar.getAttribute('data-status') == 'loaded');
    expect(avatar.getAttribute('data-status'), 'loaded');
    expect(web.document.getElementById('fallback'), isNull);

    update(() => src = 'data:image/png;base64,broken');
    await _until(() => avatar.getAttribute('data-status') == 'error');
    expect(avatar.getAttribute('data-status'), 'error');
    expect(web.document.getElementById('fallback'), isNotNull);
  });

  testClient('an authored button holds its action and follows its field set', (
    tester,
  ) async {
    final work = Completer<void>();
    var presses = 0;
    late void Function(void Function()) update;
    var locked = false;
    tester.pumpComponent(
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return fieldset(disabled: locked, [
            SdkPrimitive(
              definition: buttonPrimitive,
              options: SdkButtonOptions(
                action: () {
                  presses++;
                  return work.future;
                },
              ),
              builder: (instance) {
                final root = instance.parts.root.resolve(null);
                return SdkDomPart(
                  slot: 'root',
                  tag: 'button',
                  id: 'save',
                  attributes: {
                    'type': root.type.name,
                    if (root.pending) 'aria-busy': 'true',
                    if (root.disabled) 'data-disabled': '',
                  },
                  events: {'click': (_) => root.press()},
                );
              },
            ),
          ]);
        },
      ),
    );
    await pumpEventQueue();
    final save = web.document.getElementById('save') as web.HTMLElement;
    save.click();
    await pumpEventQueue();
    expect(save.getAttribute('aria-busy'), 'true');
    save.click();
    expect(presses, 1);
    work.complete();
    await pumpEventQueue();
    expect(save.hasAttribute('aria-busy'), isFalse);

    update(() => locked = true);
    await pumpEventQueue();
    await pumpEventQueue();
    expect(save.hasAttribute('data-disabled'), isTrue);
  });
}
