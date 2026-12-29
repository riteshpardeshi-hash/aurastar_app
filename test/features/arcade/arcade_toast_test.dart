import 'package:aura_app/features/ai_ads/widgets/ai_ui.dart';
import 'package:aura_app/features/arcade/pop/arcade_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// The card after a run used to be a SnackBar with a "Flex" button, which Flutter keeps on
// screen until it's pressed: it followed the player to Home (28 Dec 2026).
void main() {
  const won = ArcadeToastText('+200 Aura', 'New best 100 / 100 · birthday double', aura: 200, birthday: true);
  final title = find.byKey(const Key('arcade-toast-title'));

  Future<OverlayState> host(WidgetTester tester, {MediaQueryData? media}) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: media == null ? null : (_, child) => MediaQuery(data: media, child: child!),
        home: const Scaffold(body: SizedBox.expand()),
      ),
    );
    return tester.state<NavigatorState>(find.byType(Navigator)).overlay!;
  }

  tearDown(ArcadeToast.dismiss);

  testWidgets('leaves by itself, with the Flex button on it', (tester) async {
    ArcadeToast.show(await host(tester), won, onFlex: () {});
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('+200 Aura'), findsOneWidget);
    expect(find.text('🎂 ×2'), findsOneWidget);
    expect(find.byKey(const Key('arcade-toast-flex')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2100));
    await tester.pumpAndSettle();
    expect(title, findsNothing);
  });

  testWidgets('Flex closes it and opens the flex card', (tester) async {
    var flexed = 0;
    ArcadeToast.show(await host(tester), won, onFlex: () => flexed++);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('arcade-toast-flex')));
    await tester.pump();
    expect(flexed, 1);
    expect(title, findsNothing);
  });

  testWidgets('can be swiped away, and a new card replaces the last', (tester) async {
    final overlay = await host(tester);
    ArcadeToast.show(overlay, won);
    await tester.pump(const Duration(milliseconds: 400));
    ArcadeToast.show(overlay, const ArcadeToastText('Best stays 72 / 100', 'Beat it to earn more Aura.'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(title, findsOneWidget);
    expect(find.text('Best stays 72 / 100'), findsOneWidget);
    await tester.fling(title, const Offset(0, -200), 1500);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(title, findsNothing);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final overlay = await host(tester, media: const MediaQueryData(size: Size(320, 640), textScaler: TextScaler.linear(1.6)));
    ArcadeToast.show(overlay, won, onFlex: () {});
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('other pop-ups with a button leave by themselves too', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    }))));
    AiUi.toast(ctx, 'Out of credits', action: SnackBarAction(label: 'Ask for more', onPressed: () {}));
    await tester.pumpAndSettle();
    expect(find.text('Out of credits'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Out of credits'), findsNothing);
  });
}
