import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream position.test.ts placement and arrow cases.
/// Upstream `computePlacement(anchor, size, viewport, options)` maps onto
/// `placePopupDetails` with `gap` for sideOffset and `padding` for
/// collisionPadding.
PopupPlacementDetails place(
  AnchorBox anchor, {
  double width = 200,
  double height = 300,
  AnchorBox viewport = (x: 0, y: 0, width: 1000, height: 800),
  PopupSide side = PopupSide.bottom,
  PopupAlign align = PopupAlign.start,
  double sideOffset = 4,
  double alignOffset = 0,
  bool rtl = false,
}) => placePopupDetails(
  anchor,
  width: width,
  height: height,
  viewport: viewport,
  side: side,
  align: align,
  gap: sideOffset,
  alignOffset: alignOffset,
  padding: 8,
  rtl: rtl,
);

void main() {
  group('placement', () {
    test('opens below the anchor, lined up with its start', () {
      final r = place((x: 100, y: 100, width: 80, height: 30));
      expect((r.x, r.y, r.side), (100, 134, PopupSide.bottom));
    });

    test('flips above when there is no room below', () {
      final r = place((x: 100, y: 700, width: 80, height: 30));
      expect((r.y, r.side), (396, PopupSide.top));
    });

    test('stays below when neither side fits but below has more room', () {
      final r = place((x: 100, y: 300, width: 80, height: 30), height: 700);
      expect(r.side, PopupSide.bottom);
    });

    test('shifts along the anchor to stay on screen', () {
      final r = place((x: 950, y: 100, width: 40, height: 30));
      expect(r.x, 1000 - 200 - 8);
    });

    test('submenus flip to the left when there is no room on the right', () {
      final r = place(
        (x: 850, y: 100, width: 120, height: 30),
        side: PopupSide.right,
        sideOffset: 0,
      );
      expect((r.x, r.side), (650, PopupSide.left));
    });

    test('start means the right edge in right-to-left layouts', () {
      final r = place((x: 500, y: 100, width: 80, height: 30), rtl: true);
      expect(r.x, 580 - 200);
    });

    test('inline-start and inline-end are start and end', () {
      const anchor = (x: 500.0, y: 100.0, width: 80.0, height: 30.0);
      for (final rtl in [false, true]) {
        expect(
          place(anchor, side: PopupSide.inlineStart, rtl: rtl),
          place(anchor, side: PopupSide.start, rtl: rtl),
        );
        expect(
          place(anchor, side: PopupSide.inlineEnd, rtl: rtl),
          place(anchor, side: PopupSide.end, rtl: rtl),
        );
      }
      expect(place(anchor, side: PopupSide.inlineStart).side, PopupSide.left);
      expect(
        place(anchor, side: PopupSide.inlineStart, rtl: true).side,
        PopupSide.right,
      );
      // A drawer takes the same logical values.
      DrawerSide edge(DrawerSide side, bool rtl) =>
          DrawerController(side: side).physical(rtl);
      expect(edge(DrawerSide.inlineStart, false), DrawerSide.left);
      expect(edge(DrawerSide.inlineStart, true), DrawerSide.right);
      expect(edge(DrawerSide.inlineEnd, false), DrawerSide.right);
      expect(edge(DrawerSide.inlineEnd, true), DrawerSide.left);
      expect(DrawerSide.inlineStart.attribute, 'inline-start');
      expect(DrawerSide.inlineEnd.isLogical, isTrue);
    });

    test('reports the space left below for sizing', () {
      final r = place((x: 100, y: 100, width: 80, height: 30));
      expect(r.availableHeight, 800 - 8 - 134);
    });

    test(
      'leaves with an anchor scrolled off screen instead of staying behind at the edge',
      () {
        final r = place((x: -600, y: 100, width: 80, height: 30));
        expect(r.x, -600 + 80);
      },
    );

    test(
      'goes inside an anchor bigger than it when neither side has room, like a context area',
      () {
        final r = place((x: 0, y: 0, width: 1000, height: 800));
        expect((r.x, r.y, r.side), (8, 800 - 300 - 8, PopupSide.bottom));
        expect(r.availableHeight, 800 - 16);
      },
    );

    test('leaves with a big anchor scrolled off screen', () {
      final r = place((x: 0, y: -2000, width: 1000, height: 800));
      expect(r.y, -2000 + 800 + 4);
    });

    test('keeps an alignOffset that takes it past the anchor when it fits', () {
      final r = place((
        x: 100,
        y: 100,
        width: 80,
        height: 30,
      ), alignOffset: 200);
      expect(r.x, 300);
    });

    test('keeps to the part of the page a pinch zoom shows', () {
      const zoomed = (x: 640.0, y: 200.0, width: 640.0, height: 400.0);
      final r = place((
        x: 1100,
        y: 300,
        width: 80,
        height: 30,
      ), viewport: zoomed);
      expect((r.x, r.side), (640 + 640 - 200 - 8, PopupSide.bottom));
      expect(r.availableHeight, 200 + 400 - 8 - 334);
      final flipped = place((
        x: 1100,
        y: 500,
        width: 80,
        height: 30,
      ), viewport: zoomed);
      expect((flipped.y, flipped.side), (500 - 4 - 300, PopupSide.top));
    });
  });

  group('arrow offset', () {
    // Upstream arrowOffset is the anchor center along the facing edge, kept
    // arrowPadding from the corners: placePopupArrow's `center`.
    const popup = (x: 100.0, y: 200.0, width: 200.0, height: 80.0);
    int offset(AnchorBox anchor, PopupSide side) => placePopupArrow(
      anchor: anchor,
      popup: popup,
      side: side,
      length: 0,
      padding: 6,
    ).center;

    test("is where the anchor's center falls along the edge facing it", () {
      expect(
        offset((x: 150, y: 150, width: 40, height: 20), PopupSide.bottom),
        70,
      );
      expect(
        offset((x: 20, y: 220, width: 40, height: 20), PopupSide.right),
        30,
      );
    });

    test('stays arrowPadding away from the corners', () {
      expect(
        offset((x: 0, y: 150, width: 20, height: 20), PopupSide.bottom),
        6,
      );
      expect(
        offset((x: 400, y: 150, width: 20, height: 20), PopupSide.top),
        194,
      );
    });
  });
}
