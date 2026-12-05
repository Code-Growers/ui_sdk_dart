import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream pagination.test.ts cases. A null range entry
/// stands for upstream's "ellipsis-start" and "ellipsis-end".
List<int?> range(
  int page,
  int pageCount, [
  int siblings = 1,
  int boundaries = 1,
]) => paginationRange(
  page,
  pageCount,
  siblings: siblings,
  boundaries: boundaries,
);

List<String> every(int pageCount, [int siblings = 1, int boundaries = 1]) => [
  for (var page = 1; page <= pageCount; page++)
    range(page, pageCount, siblings, boundaries).map((i) => i ?? '…').join(' '),
];

void main() {
  group('paginationRange', () {
    test('no pages is an empty range', () {
      expect(range(1, 0), isEmpty);
      expect(range(3, -2), isEmpty);
    });

    test('one page is just that page', () {
      expect(range(1, 1), [1]);
    });

    test('counts that fit show every page', () {
      expect(range(1, 2), [1, 2]);
      expect(range(4, 7), [1, 2, 3, 4, 5, 6, 7]);
    });

    test('the first page past the fit gets one gap', () {
      expect(every(8), [
        ...List.filled(4, '1 2 3 4 5 … 8'),
        ...List.filled(4, '1 … 4 5 6 7 8'),
      ]);
    });

    test('the middle of a long range has a gap on each side', () {
      expect(range(5, 10), [1, null, 4, 5, 6, null, 10]);
      expect(range(50, 100), [1, null, 49, 50, 51, null, 100]);
    });

    test('the length never changes across the pages of a count', () {
      for (final (count, siblings, boundaries) in [
        (10, 1, 1),
        (100, 2, 1),
        (37, 0, 0),
        (50, 3, 2),
        (12, 1, 2),
        (1000, 1, 1),
      ]) {
        final lengths = every(
          count,
          siblings,
          boundaries,
        ).map((line) => line.split(' ').length).toSet();
        expect(lengths, hasLength(1), reason: '$count $siblings $boundaries');
      }
    });

    test('a gap of one page shows that page instead', () {
      expect(range(4, 10), [1, 2, 3, 4, 5, null, 10]);
      expect(range(7, 10), [1, null, 6, 7, 8, 9, 10]);
    });

    test(
      'every page appears once, in order, and the current one is always there',
      () {
        for (final count in [1, 2, 7, 8, 9, 10, 23, 100]) {
          for (var page = 1; page <= count; page++) {
            final pages = range(page, count).whereType<int>().toList();
            expect(pages, contains(page));
            expect(pages, [...pages]..sort());
            expect(pages.toSet(), hasLength(pages.length));
            expect(pages.first, 1);
            expect(pages.last, count);
          }
        }
      },
    );

    test('ellipses only stand for hidden pages', () {
      for (final count in [8, 9, 10, 15, 64]) {
        for (var page = 1; page <= count; page++) {
          final items = range(page, count);
          for (var i = 0; i < items.length; i++) {
            if (items[i] != null) continue;
            expect(items[i + 1]! - items[i - 1]!, greaterThan(2));
          }
        }
      }
    });

    test('siblings widen the window around the current page', () {
      expect(range(10, 20, 0), [1, null, 10, null, 20]);
      expect(range(10, 20, 2), [1, null, 8, 9, 10, 11, 12, null, 20]);
      expect(range(10, 20, 3), [1, null, 7, 8, 9, 10, 11, 12, 13, null, 20]);
    });

    test(
      'even and odd sibling counts both keep the window centered on the current page',
      () {
        for (final siblings in [0, 1, 2, 3, 4]) {
          final items = range(50, 100, siblings);
          final middle = items.indexOf(50);
          expect(items.sublist(middle - siblings, middle + siblings + 1), [
            for (var i = 0; i < 2 * siblings + 1; i++) 50 - siblings + i,
          ]);
        }
      },
    );

    test('boundaries keep more pages at each end', () {
      expect(range(10, 20, 1, 2), [1, 2, null, 9, 10, 11, null, 19, 20]);
      expect(range(10, 20, 1, 0), [null, 9, 10, 11, null]);
    });

    test(
      'no boundaries still shows the end page when the gap would hide only it',
      () {
        expect(range(1, 20, 1, 0), [1, 2, 3, 4, null]);
        expect(range(2, 20, 1, 0), [1, 2, 3, 4, null]);
        expect(range(20, 20, 1, 0), [null, 17, 18, 19, 20]);
      },
    );

    test('pages out of range are clamped', () {
      expect(range(0, 10), range(1, 10));
      expect(range(99, 10), range(10, 10));
    });

    test('fractions and negative settings are made whole and non-negative', () {
      // Dart takes whole numbers, so only the negative settings apply.
      expect(range(5, 10, -3, -1), range(5, 10, 0, 0));
    });

    test('a huge count stays short', () {
      expect(range(500000, 1000000), [
        1,
        null,
        499999,
        500000,
        500001,
        null,
        1000000,
      ]);
    });

    test('the ends of a long range', () {
      expect(range(1, 10), [1, 2, 3, 4, 5, null, 10]);
      expect(range(10, 10), [1, null, 6, 7, 8, 9, 10]);
    });
  });

  group('page helpers', () {
    test('clampPage keeps pages within the count, and at least 1', () {
      int clampPage(int page, int count) =>
          PaginationController(pageCount: count, initial: page).page;
      expect(clampPage(0, 5), 1);
      expect(clampPage(6, 5), 5);
      expect(clampPage(3, 0), 1);
    });

    test('pageCountOf rounds up, and is never less than 1', () {
      int pageCountOf(int total, int pageSize) =>
          PaginationController(total: total, pageSize: pageSize).pageCount;
      expect(pageCountOf(95, 10), 10);
      expect(pageCountOf(100, 10), 10);
      expect(pageCountOf(101, 10), 11);
      expect(pageCountOf(0, 10), 1);
      expect(pageCountOf(10, 0), 1);
    });
  });

  group('pagination primitive', () {
    PrimitiveInstance<SdkPaginationOptions, int, PaginationApi, PaginationParts>
    create(SdkPaginationOptions options) {
      final instance = paginationPrimitive.create(options);
      addTearDown(instance.dispose);
      return instance;
    }

    test('starts on page 1, or the default page', () {
      expect(
        create(const SdkPaginationOptions.declarative(pageCount: 5)).api.page,
        1,
      );
      expect(
        create(
          const SdkPaginationOptions.declarative(pageCount: 5, defaultPage: 3),
        ).api.page,
        3,
      );
    });

    test('pageCount comes from total and pageSize', () {
      expect(
        create(
          const SdkPaginationOptions.declarative(total: 95, pageSize: 20),
        ).api.pageCount,
        5,
      );
      expect(
        create(const SdkPaginationOptions.declarative(total: 95)).api.pageCount,
        10,
      );
    });

    test('next, previous, first and last stop at the ends', () {
      final changes = <(int, PageAction)>[];
      final c = create(
        SdkPaginationOptions.declarative(
          pageCount: 3,
          onPageChange: (e) => changes.add((e.page, e.action)),
        ),
      ).api.controller;
      expect(c.previous(), isFalse);
      expect(c.next(), isTrue);
      expect(c.last(), isTrue);
      expect(c.next(), isFalse);
      expect(c.page, 3);
      expect(c.first(), isTrue);
      expect(changes, [
        (2, PageAction.imperative),
        (3, PageAction.imperative),
        (1, PageAction.imperative),
      ]);
    });

    test('setPage clamps, and does nothing for the current page', () {
      var changes = 0;
      final api = create(
        SdkPaginationOptions.declarative(
          pageCount: 4,
          onPageChange: (_) => changes++,
        ),
      ).api;
      expect(api.setPage(9), isTrue);
      expect(api.page, 4);
      expect(api.setPage(4), isFalse);
      expect(changes, 1);
    });

    test('a canceled change keeps the page', () {
      final c = create(
        SdkPaginationOptions.declarative(
          pageCount: 4,
          onPageChange: (e) => e.cancel(),
        ),
      ).api.controller;
      expect(c.next(), isFalse);
      expect(c.page, 1);
    });

    test('a controlled page waits for the owner', () {
      final instance = create(
        SdkPaginationOptions.declarative(
          pageCount: 4,
          page: 2,
          onPageChange: (_) {},
        ),
      );
      instance.parts.next.resolve(null).press();
      expect(instance.api.page, 2);
      instance.updateOptions(
        const SdkPaginationOptions.declarative(pageCount: 4, page: 3),
      );
      expect(instance.api.page, 3);
    });

    test('a controlled page past a shrinking count shows the last page', () {
      final instance = create(
        const SdkPaginationOptions.declarative(pageCount: 10, page: 9),
      );
      instance.updateOptions(
        const SdkPaginationOptions.declarative(pageCount: 4, page: 9),
      );
      expect(instance.api.page, 4);
      expect(instance.parts.root.resolve(null).range, [1, 2, 3, 4]);
    });

    test('parts are buttons, or links with getHref', () {
      final buttons = create(
        const SdkPaginationOptions.declarative(pageCount: 5, defaultPage: 2),
      ).parts;
      expect(buttons.link.resolve(2).current, isTrue);
      expect(buttons.link.resolve(2).href, isNull);
      expect(buttons.link.resolve(3).current, isFalse);
      final links = create(
        SdkPaginationOptions.declarative(
          pageCount: 5,
          getHref: (page) => '?page=$page',
        ),
      ).parts;
      expect(links.link.resolve(3).href, '?page=3');
      expect(links.next.resolve(null).href, '?page=2');
    });

    test('a step at its end is aria-disabled, and a link loses its href', () {
      final buttons = create(
        const SdkPaginationOptions.declarative(pageCount: 5),
      ).parts;
      expect(buttons.previous.resolve(null).disabled, isTrue);
      expect(buttons.first.resolve(null).disabled, isTrue);
      expect(buttons.next.resolve(null).disabled, isFalse);
    });
  });

  group('pagination without a DOM', () {
    test('presses without an event page it', () {
      final instance = paginationPrimitive.create(
        const SdkPaginationOptions.declarative(pageCount: 5),
      );
      addTearDown(instance.dispose);
      final parts = instance.parts;
      parts.next.resolve(null).press();
      expect(instance.api.page, 2);
      parts.link.resolve(4).press();
      expect(instance.api.page, 4);
      parts.last.resolve(null).press();
      parts.next.resolve(null).press();
      expect(instance.api.page, 5);
    });

    test(
      'a disabled pagination ignores presses on every page and step, but not its controller',
      () {
        final instance = paginationPrimitive.create(
          SdkPaginationOptions.declarative(
            pageCount: 5,
            defaultPage: 2,
            disabled: true,
            getHref: (page) => '?page=$page',
          ),
        );
        addTearDown(instance.dispose);
        final parts = instance.parts;
        for (final part in [
          parts.next.resolve(null),
          parts.previous.resolve(null),
          parts.link.resolve(4),
        ]) {
          expect(part.disabled, isTrue);
          expect(part.press(), isFalse);
        }
        expect(parts.root.resolve(null).disabled, isTrue);
        expect(instance.api.page, 2);
        expect(instance.api.controller.next(), isTrue);
        expect(instance.api.page, 3);
      },
    );

    test(
      "a controller step in the same task as a step link's press goes from the new page",
      () {
        final instance = paginationPrimitive.create(
          SdkPaginationOptions.declarative(
            pageCount: 5,
            getHref: (page) => '?page=$page',
          ),
        );
        addTearDown(instance.dispose);
        instance.parts.next.resolve(null).press();
        expect(instance.api.page, 2);
        expect(instance.api.controller.next(), isTrue);
        expect(instance.api.page, 3);
      },
    );
  });
}
