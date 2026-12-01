import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/shared/widgets/app_network_image.dart';

// Regression coverage for "thumbnails take noticeable time on Home and Search":
// images used to load through Image.network, keyed by the freshly re-signed URL
// (a miss on every visit) and decoded at full size.
void main() {
  const signedA = 'https://b.s3.amazonaws.com/thumbs/abc.jpg'
      '?X-Amz-Date=20261201T010000Z&X-Amz-Signature=aaaa&x-id=GetObject';
  const signedB = 'https://b.s3.amazonaws.com/thumbs/abc.jpg'
      '?X-Amz-Date=20261201T020000Z&X-Amz-Signature=bbbb&x-id=GetObject';

  Future<CachedNetworkImage> pumpImage(WidgetTester tester, String url,
      {double? width, double ratio = 3}) async {
    await tester.pumpWidget(MediaQuery(
      data: MediaQueryData(devicePixelRatio: ratio),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(width: 54, height: 54, child: AppNetworkImage(url, width: width)),
        ),
      ),
    ));
    return tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage));
  }

  testWidgets('a re-signed URL for the same picture uses the same disk-cache key',
      (tester) async {
    final a = await pumpImage(tester, signedA);
    final b = await pumpImage(tester, signedB);
    expect(a.cacheKey, 'https://b.s3.amazonaws.com/thumbs/abc.jpg');
    expect(b.cacheKey, a.cacheKey);
  });

  testWidgets('decodes at the shown size, not full size', (tester) async {
    // 54 logical px × 3 = 162 px, rounded up to a 64 px step.
    final fromLayout = await pumpImage(tester, signedA);
    expect(fromLayout.memCacheWidth, 192);
    final explicit = await pumpImage(tester, signedA, width: 22, ratio: 2);
    expect(explicit.memCacheWidth, 64);
  });

  testWidgets('an empty URL shows the error/placeholder and loads nothing', (tester) async {
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: AppNetworkImage('', error: Text('no pic')),
    ));
    expect(find.byType(CachedNetworkImage), findsNothing);
    expect(find.text('no pic'), findsOneWidget);
  });

  test('the provider twin is keyed the same way', () {
    final p = appImageProvider(signedA, maxWidth: 256) as CachedNetworkImageProvider;
    expect(p.cacheKey, 'https://b.s3.amazonaws.com/thumbs/abc.jpg');
    expect(p.maxWidth, 256);
  });
}
