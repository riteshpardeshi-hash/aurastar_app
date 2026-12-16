import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'package:aura_app/shared/widgets/offer_view_tracker.dart';

// Decision 10: an offer view counts when at least half the card is on screen for a second.
void main() {
  setUp(() => VisibilityDetectorController.instance.updateInterval = Duration.zero);

  Widget host(ScrollController ctrl, VoidCallback onView, {double spacer = 0}) => MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 600,
            child: ListView(controller: ctrl, children: [
              SizedBox(height: spacer),
              OfferViewTracker(
                detectorKey: const Key('offer-view-o1'),
                onView: onView,
                child: const SizedBox(height: 200, child: Text('offer')),
              ),
              const SizedBox(height: 1600),
            ]),
          ),
        ),
      );

  testWidgets('counts only after a full second on screen', (tester) async {
    var views = 0;
    final ctrl = ScrollController();
    await tester.pumpWidget(host(ctrl, () => views++));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    expect(views, 0);
    await tester.pump(const Duration(milliseconds: 150));
    expect(views, 1);
  });

  testWidgets('a quick scroll past does not count', (tester) async {
    var views = 0;
    final ctrl = ScrollController();
    await tester.pumpWidget(host(ctrl, () => views++));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    ctrl.jumpTo(1000); // card leaves the screen before the second is up
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(views, 0);
  });

  testWidgets('less than half on screen never counts', (tester) async {
    var views = 0;
    final ctrl = ScrollController();
    // 600 px viewport, card starts at 520: only 80 of its 200 px (40%) are visible.
    await tester.pumpWidget(host(ctrl, () => views++, spacer: 520));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(views, 0);
  });

  testWidgets('counts again after leaving the screen and coming back', (tester) async {
    var views = 0;
    final ctrl = ScrollController();
    await tester.pumpWidget(host(ctrl, () => views++));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1100));
    expect(views, 1);
    ctrl.jumpTo(1000);
    await tester.pump();
    ctrl.jumpTo(0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1100));
    expect(views, 2);
  });
}
