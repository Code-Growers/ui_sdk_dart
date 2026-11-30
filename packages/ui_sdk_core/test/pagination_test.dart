import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('owner acknowledgements wait for the request to be accepted', () {
    var veto = true;
    late final PaginationController c;
    c = PaginationController(
      pageCount: 5,
      controlled: true,
      onPageChange: (event) {
        c.syncPage(event.page);
        expect(c.page, 1);
        if (veto) event.cancel();
      },
    );
    var notifications = 0;
    c.addListener(() => notifications++);
    expect(c.next(), isFalse);
    expect(c.page, 1);
    expect(notifications, 0);
    veto = false;
    expect(c.next(), isTrue);
    expect(c.page, 2);
    expect(notifications, 1);
  });
  test('windows preserve length, page order and upstream gap placements', () {
    expect(paginationRange(5, 10), [1, null, 4, 5, 6, null, 10]);
    expect(paginationRange(4, 10), [1, 2, 3, 4, 5, null, 10]);
    expect(paginationRange(100, 10), [1, null, 6, 7, 8, 9, 10]);
    expect(paginationRange(1, 0), isEmpty);
    for (var boundaries = 0; boundaries <= 2; boundaries++) {
      for (var siblings = 0; siblings <= 2; siblings++) {
        for (var page = 1; page <= 20; page++) {
          final items = paginationRange(
            page,
            20,
            boundaries: boundaries,
            siblings: siblings,
          );
          expect(items.length, 2 * (boundaries + siblings) + 3);
          final pages = items.whereType<int>().toList();
          if (boundaries + siblings > 0 || page != 1 && page != 20) {
            expect(pages, contains(page));
          }
          expect(pages, orderedEquals(pages.toSet().toList()..sort()));
        }
      }
    }
  });
  test('page requests can be vetoed; only accepted changes notify', () {
    final reasons = <PageAction>[];
    final c = PaginationController(
      total: 23,
      pageSize: 5,
      onPageChange: (e) {
        reasons.add(e.action);
        if (e.page == 3) e.cancel();
      },
    );
    var updates = 0;
    c.addListener(() => updates++);
    expect(c.pageCount, 5);
    expect(c.previous(), isFalse);
    expect(c.next(), isTrue);
    expect(c.setPage(3, action: PageAction.page), isFalse);
    expect(c.last(), isTrue);
    expect(c.setPage(100), isFalse);
    expect(c.page, 5);
    expect(updates, 2);
    expect(reasons, [
      PageAction.imperative,
      PageAction.page,
      PageAction.imperative,
    ]);
  });
}
