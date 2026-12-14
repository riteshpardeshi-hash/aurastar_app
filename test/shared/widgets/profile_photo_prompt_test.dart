import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/shared/widgets/profile_photo_prompt.dart';

// The client, 12 Dec 2026: the profile photo is optional, but a challenge needs it. A player
// without one is asked to add it before a challenge, and warned when they skip it at setup.
void main() {
  Future<bool?> run(
    WidgetTester tester,
    Future<bool> Function(BuildContext) action,
  ) async {
    bool? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await action(context),
          child: const Text('go'),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('a player with a photo goes straight to the challenge', (tester) async {
    final result = await run(
      tester,
      (c) => ensureProfilePhoto(c, loadAvatar: () async => 'https://cdn/me.jpg'),
    );
    expect(find.byKey(const Key('photo-needed-dialog')), findsNothing);
    expect(result, isTrue);
  });

  testWidgets('no photo: asked first, and "Not now" keeps them out', (tester) async {
    bool? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async =>
              result = await ensureProfilePhoto(context, loadAvatar: () async => ''),
          child: const Text('go'),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('photo-needed-dialog')), findsOneWidget);
    expect(find.textContaining('your own face'), findsOneWidget);
    await tester.tap(find.byKey(const Key('photo-dialog-stay')));
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });

  testWidgets('no photo: "Add photo" opens Edit profile and lets them in once added',
      (tester) async {
    var avatar = '';
    bool? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await ensureProfilePhoto(
            context,
            loadAvatar: () async => avatar,
            editProfile: (_) => Scaffold(
              body: TextButton(
                onPressed: () {
                  avatar = 'https://cdn/me.jpg';
                  Navigator.pop(context);
                },
                child: const Text('save photo'),
              ),
            ),
          ),
          child: const Text('go'),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('photo-dialog-go')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('save photo'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  testWidgets('a profile that could not be loaded is not blocked (the server checks)',
      (tester) async {
    final result = await run(tester, (c) => ensureProfilePhoto(c, loadAvatar: () async => null));
    expect(result, isTrue);
  });

  testWidgets('skipping the photo at setup warns about challenges; continue anyway works',
      (tester) async {
    bool? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await askAddPhotoBeforeContinuing(context),
          child: const Text('go'),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('skip-photo-dialog')), findsOneWidget);
    expect(find.textContaining("won't be able to take part in challenges"), findsOneWidget);
    expect(find.text('Continue anyway'), findsOneWidget);
    await tester.tap(find.text('Continue anyway'));
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });
}
