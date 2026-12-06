@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'loaded, replaced, failed and removed image update slots and callbacks',
    (tester) async {
      const pixel =
          'data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==';
      final statuses = <AvatarStatus>[];
      tester.pumpComponent(
        SdkAvatar(
          id: 'avatar',
          alt: 'Ada',
          fallback: span([.text('AL')]),
          src: pixel,
          onStatus: (s, _) => statuses.add(s),
        ),
      );
      final root = web.document.getElementById('avatar')!;
      Future<void> waitFor(String status) async {
        for (
          var i = 0;
          i < 100 && root.getAttribute('data-loading-status') != status;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        expect(
          root.getAttribute('data-loading-status'),
          status,
          reason: '$statuses ${root.outerHTML}',
        );
      }

      await waitFor('loaded');
      final img = root.querySelector('img') as web.HTMLImageElement;
      expect(img.hasAttribute('aria-hidden'), false);
      expect(img.alt, 'Ada');
      expect(root.querySelector('[data-slot="avatar-fallback"]'), isNull);
      img.src = 'data:image/png;base64,bm90IGFuIGltYWdl';
      await waitFor('error');
      expect(img.getAttribute('aria-hidden'), 'true');
      expect(
        root.querySelector('[data-slot="avatar-fallback"]')!.textContent,
        'AL',
      );
      img.remove();
      await waitFor('idle');
      expect(
        statuses,
        containsAllInOrder([
          AvatarStatus.loaded,
          AvatarStatus.error,
          AvatarStatus.idle,
        ]),
      );
    },
  );
}
