import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'package:aura_app/core/services/api_client.dart';
import 'package:aura_app/core/services/upload_queue_service.dart';
import 'package:aura_app/features/video/screens/preview_screen.dart';

// Regression coverage: a network drop mid-upload puts the screen into the
// `failed` state and arms an auto-retry timer. Because
// `_upload()` had no re-entrancy guard, that timer firing and a manual tap
// of "Retry Upload" could both be mid-flight at once (the race window is
// the `await` before either call updates `_uploadState`) — each running
// its own presign + S3 PUT + create-submission sequence. Whichever finished
// last simply overwrote `_uploadState`, so a successful upload could get
// clobbered back to `failed`, leaving the user stuck on an error screen
// despite (possibly duplicate) submissions having gone through.
//
// A fake VideoPlayerPlatform stands in for the plugin (no platform channel
// is registered in `flutter test`) so PreviewScreen's real initState/build
// path runs unmodified.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  VideoPlayerPlatform.instance = _FakeVideoPlayerPlatform();

  late File videoFile;
  late int presignCalls;
  late int s3PutCalls;
  late int createSubmissionCalls;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({
      'api_access_token': 'test-access-token',
      'api_refresh_token': 'test-refresh-token',
      'api_user_id': 'user-1',
    });
    SharedPreferences.setMockInitialValues({});

    videoFile = File(
        '${Directory.systemTemp.path}/preview_screen_test_${DateTime.now().microsecondsSinceEpoch}.mp4');
    await videoFile.writeAsBytes(List<int>.filled(256, 1));

    presignCalls = 0;
    s3PutCalls = 0;
    createSubmissionCalls = 0;

    ApiClient.httpClient = MockClient((request) async {
      if (request.method == 'PUT' &&
          request.url.host == 'mock-upload.example') {
        s3PutCalls++;
        return http.Response('', 200);
      }
      if (request.url.path.endsWith('/submissions/presign')) {
        presignCalls++;
        return http.Response(
          jsonEncode({
            'status': 'success',
            'data': {
              'uploadUrl': 'https://mock-upload.example/put',
              'videoId': 'video-$presignCalls',
            },
          }),
          200,
        );
      }
      if (request.method == 'POST' &&
          request.url.path.endsWith('/submissions')) {
        createSubmissionCalls++;
        return http.Response(
          jsonEncode({
            'status': 'success',
            'data': {
              'submission': {'_id': 'submission-$createSubmissionCalls'},
            },
          }),
          200,
        );
      }
      return http.Response(jsonEncode({'status': 'fail'}), 404);
    });
  });

  tearDown(() async {
    ApiClient.httpClient = http.Client();
    if (await videoFile.exists()) await videoFile.delete();
  });

  // Inside runAsync: real time, as long as a busy machine needs (15 s at most).
  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 150 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    }
  }

  bool shows(String text) => find.textContaining(text).evaluate().isNotEmpty;

  // Submit asks "are you sure?" first (client, 29 Dec 2026). Inside runAsync: real time.
  Future<void> sayYes(WidgetTester tester) async {
    await until(tester, () => find.byKey(const Key('scoring-yes')).evaluate().isNotEmpty);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('scoring-yes')));
    await tester.pump();
  }

  testWidgets(
      'tapping Submit twice back-to-back only runs one upload, not two',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: PreviewScreen(
        videoPath: videoFile.path,
        challengeTitle: 'Test Challenge',
        challengeId: 'challenge-1',
      ),
    ));
    // Let initState's video initialization settle.
    await tester.pump();
    await tester.pump();

    final submitButton = find.text('Submit for Aura Score');
    expect(submitButton, findsOneWidget);

    // Two taps fired back-to-back reproduce the real race: the first tap's
    // _upload() sets the in-flight guard synchronously before its first
    // await, so the second tap's _upload() call must see it and bail —
    // exactly the same guard that has to hold between the auto-retry timer
    // and a manual "Retry Upload" tap in `failed` state. Wrapped in
    // runAsync() because UploadQueueService.hasInternet() does a real TCP
    // connect attempt, which needs the real event loop (not the fake-clock
    // zone `pump()` runs in) to ever resolve.
    await tester.runAsync(() async {
      await tester.tap(submitButton);
      await tester.tap(submitButton);
      await sayYes(tester);
      await until(tester, () => createSubmissionCalls > 0);
      await Future<void>.delayed(const Duration(milliseconds: 500)); // room for a second upload
    });
    await tester.pump();

    expect(presignCalls, 1,
        reason: 'a second concurrent tap must not start its own upload '
            'while one is already in flight');
    expect(s3PutCalls, 1);
    expect(createSubmissionCalls, 1);
  });

  // The scoring's answer got lost, but the server may have scored the take: a retry must send the
  // same upload again, never a new one, which would use another of the day's scorings.
  group('a scoring answer', () {
    late List<String> sent;

    // The first answer is lost, unless given; [then] are the ones after it.
    void server(List<http.Response> then, {http.Response? first}) {
      sent = [];
      ApiClient.httpClient = MockClient((request) async {
        if (request.method == 'PUT') {
          s3PutCalls++;
          return http.Response('', 200);
        }
        if (request.url.path.endsWith('/submissions/presign')) {
          presignCalls++;
          return http.Response(
              '{"status":"success","data":{"uploadUrl":"https://mock-upload.example/put","videoId":"video-$presignCalls"}}',
              200);
        }
        if (request.method == 'POST' && request.url.path.endsWith('/submissions')) {
          sent.add((jsonDecode(request.body) as Map)['videoId'] as String);
          if (sent.length == 1) return first ?? (throw http.ClientException('connection dropped'));
          return then[sent.length - 2];
        }
        // The home screen, once the take is in.
        if (request.url.path.endsWith('/categories')) {
          return http.Response('{"status":"success","data":{"categories":[{"_id":"c1","name":"Funny","slug":"funny"}]}}', 200);
        }
        return http.Response('{"status":"fail"}', 404);
      });
    }

    final already =
        http.Response('{"status":"fail","message":"This video has already been submitted."}', 409);

    Future<void> open(WidgetTester tester, String path) async {
      await tester.pumpWidget(MaterialApp(
        home: PreviewScreen(
          key: UniqueKey(),
          videoPath: path,
          challengeTitle: 'Test Challenge',
          challengeId: 'challenge-1',
        ),
      ));
      await tester.pump();
      await tester.pump();
    }

    Future<void> tapAndWait(WidgetTester tester, String label) async {
      final before = sent.length;
      await tester.tap(find.text(label));
      await tester.pump();
      await until(tester, () => sent.length > before && (shows('Retry Upload') || shows('already sent')));
    }

    testWidgets('is not at stake when the player leaves during the upload: nothing is scored',
        (tester) async {
      server([]);
      final inner = ApiClient.httpClient;
      final uploading = Completer<void>();
      ApiClient.httpClient = MockClient((request) async {
        if (request.method == 'PUT') await uploading.future;
        return http.Response.fromStream(await inner.send(http.Request(request.method, request.url)
          ..headers.addAll(request.headers)
          ..bodyBytes = request.bodyBytes));
      });
      await open(tester, videoFile.path);
      await tester.runAsync(() async {
        await tester.tap(find.text('Submit for Aura Score'));
        await sayYes(tester);
        await until(tester, () => presignCalls > 0);
        expect(tester.widget<PopScope>(find.byType(PopScope).first).canPop, isTrue);
        await tester.pumpWidget(const SizedBox());
        uploading.complete();
        PendingUpload? pending;
        for (var i = 0; i < 150 && (pending == null || s3PutCalls == 0); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          await tester.pump();
          pending = await UploadQueueService.getPending();
        }
        expect(pending?.videoPath, videoFile.path);
        expect(pending?.videoId, isNull);
      });
      expect(s3PutCalls, 1);
      expect(sent, isEmpty);
    });

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1)); // the home screen's own timers run out
    }

    testWidgets('that got lost is retried with the same upload, even after a worded server error',
        (tester) async {
      server([http.Response('{"status":"fail","message":"Scoring is busy."}', 503), already]);
      await open(tester, videoFile.path);
      await tester.runAsync(() async {
        await tester.tap(find.text('Submit for Aura Score'));
        await sayYes(tester);
        await until(tester, () => shows('Retry Upload'));
        await tapAndWait(tester, 'Retry Upload');
        await tapAndWait(tester, 'Retry Upload');
      });

      expect(sent, ['video-1', 'video-1', 'video-1']);
      expect(presignCalls, 1);
      expect(s3PutCalls, 1);
      expect(find.text('This take was already sent. See it in My Videos.'), findsOneWidget);
      expect(await tester.runAsync(UploadQueueService.getPending), isNull);
      await close(tester);
    });

    testWidgets('that is a server error is retried with the same upload: the take may have been scored',
        (tester) async {
      server([already], first: http.Response('{"status":"error","message":"Something went wrong."}', 500));
      await open(tester, videoFile.path);
      await tester.runAsync(() async {
        await tester.tap(find.text('Submit for Aura Score'));
        await sayYes(tester);
        await until(tester, () => shows('Retry Upload'));
        await tapAndWait(tester, 'Retry Upload');
      });

      expect(sent, ['video-1', 'video-1']);
      expect(presignCalls, 1);
      expect(find.text('This take was already sent. See it in My Videos.'), findsOneWidget);
      await close(tester);
    });

    testWidgets('that is still on its way says so, not that the phone is offline', (tester) async {
      server([], first: http.Response(
          '{"status":"fail","message":"Your last video is still being scored. Try again in a moment."}', 409));
      await open(tester, videoFile.path);
      await tester.runAsync(() async {
        await tester.tap(find.text('Submit for Aura Score'));
        await sayYes(tester);
        await until(tester, () => shows('Still scoring your take'));
      });

      expect(find.text('Still scoring your take'), findsOneWidget);
      expect(find.text('Auto-retry on'), findsOneWidget);
      expect(find.byIcon(Icons.wifi_off_rounded), findsNothing);
      await close(tester);
    });

    testWidgets('that got lost is retried with the same upload after leaving the screen, without asking again',
        (tester) async {
      server([already]);
      await open(tester, videoFile.path);
      late PendingUpload pending;
      await tester.runAsync(() async {
        await tester.tap(find.text('Submit for Aura Score'));
        await sayYes(tester);
        await until(tester, () => shows('Retry Upload'));
        await tester.pumpWidget(const SizedBox());
        pending = (await UploadQueueService.getPending())!;
      });
      expect(pending.videoId, 'video-1');

      await open(tester, pending.videoPath); // as the home screen's banner does
      await tester.runAsync(() => tapAndWait(tester, 'Submit for Aura Score'));

      expect(sent, ['video-1', 'video-1']);
      expect(presignCalls, 1);
      await close(tester);
    });
  });

  // Regression coverage: the backend rejects create-submission with
  // "Face verification failed: the person in the video does not match your
  // profile." when the recorded clip doesn't match the user's profile
  // photo. Before this fix, that fell through to the generic failure branch
  // and showed "Retry Upload", which just re-runs presign/S3/create-submission
  // on the exact same video file — a request that is guaranteed to fail
  // identically every time, unlike a real network blip. The CTA must
  // instead read "Retake" and pop back to the camera without attempting
  // another upload.
  testWidgets(
      'a face-verification rejection shows Retake instead of a futile Retry Upload',
      (tester) async {
    ApiClient.httpClient = MockClient((request) async {
      if (request.method == 'PUT' &&
          request.url.host == 'mock-upload.example') {
        s3PutCalls++;
        return http.Response('', 200);
      }
      if (request.url.path.endsWith('/submissions/presign')) {
        presignCalls++;
        return http.Response(
          jsonEncode({
            'status': 'success',
            'data': {
              'uploadUrl': 'https://mock-upload.example/put',
              'videoId': 'video-$presignCalls',
            },
          }),
          200,
        );
      }
      if (request.method == 'POST' &&
          request.url.path.endsWith('/submissions')) {
        createSubmissionCalls++;
        return http.Response(
          jsonEncode({
            'status': 'fail',
            'message': 'Face verification failed: the person in the video '
                'does not match your profile.',
          }),
          400,
        );
      }
      return http.Response(jsonEncode({'status': 'fail'}), 404);
    });

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PreviewScreen(
                    videoPath: videoFile.path,
                    challengeTitle: 'Test Challenge',
                    challengeId: 'challenge-1',
                  ),
                ),
              ),
              child: const Text('Open Preview'),
            ),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('Open Preview'));
    await tester.pumpAndSettle();
    await tester.pump();
    await tester.pump();

    await tester.runAsync(() async {
      await tester.tap(find.text('Submit for Aura Score'));
      await sayYes(tester);
      await until(tester, () => shows('Update profile photo'));
    });
    await tester.pump();

    expect(createSubmissionCalls, 1);
    expect(find.text('Retry Upload'), findsNothing,
        reason: 'a face mismatch can never be fixed by resubmitting the '
            'same clip, so the generic retry CTA must not show');
    // "Retake" is the only button-worthy action for a face mismatch, so this
    // state collapses the usual two-button row to a single button — having
    // both read "Retake" and do the same thing was just confusing.
    expect(find.text('Retake'), findsOneWidget);

    await tester.tap(find.text('Retake'));
    await tester.pumpAndSettle();

    expect(find.text('Open Preview'), findsOneWidget,
        reason: 'tapping Retake should pop back to the camera, not fire '
            'another doomed upload attempt');
    expect(presignCalls, 1);
    expect(s3PutCalls, 1);
    expect(createSubmissionCalls, 1);
  });

  // Regression coverage: the face-mismatch failure only used to surface the
  // raw backend message ("...does not match your profile.") with no
  // indication of what to actually change. Since it's server-side Gemini
  // face matching against the user's stored avatar, the two things that
  // actually affect the outcome are re-framing the shot and fixing a stale
  // avatar — this test locks in that the client now says so, and that the
  // "Update profile photo" link actually gets the user to where they can
  // fix it.
  testWidgets(
      'a face-verification rejection shows an actionable tip and a working '
      'link to update the profile photo', (tester) async {
    ApiClient.httpClient = MockClient((request) async {
      if (request.method == 'PUT' &&
          request.url.host == 'mock-upload.example') {
        s3PutCalls++;
        return http.Response('', 200);
      }
      if (request.url.path.endsWith('/submissions/presign')) {
        presignCalls++;
        return http.Response(
          jsonEncode({
            'status': 'success',
            'data': {
              'uploadUrl': 'https://mock-upload.example/put',
              'videoId': 'video-$presignCalls',
            },
          }),
          200,
        );
      }
      if (request.method == 'POST' &&
          request.url.path.endsWith('/submissions')) {
        createSubmissionCalls++;
        return http.Response(
          jsonEncode({
            'status': 'fail',
            'message': 'Face verification failed: the person in the video '
                'does not match your profile.',
          }),
          400,
        );
      }
      return http.Response(jsonEncode({'status': 'fail'}), 404);
    });

    await tester.pumpWidget(MaterialApp(
      home: PreviewScreen(
        videoPath: videoFile.path,
        challengeTitle: 'Test Challenge',
        challengeId: 'challenge-1',
      ),
    ));
    await tester.pump();
    await tester.pump();

    await tester.runAsync(() async {
      await tester.tap(find.text('Submit for Aura Score'));
      await sayYes(tester);
      await until(tester, () => shows('the only'));
    });
    await tester.pump();

    expect(
      find.textContaining('the only'),
      findsOneWidget,
      reason: 'the raw backend message alone gives the user nothing to act '
          'on; the client should explain what to fix',
    );
    expect(find.text('Update profile photo'), findsOneWidget);

    await tester.tap(find.text('Update profile photo'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Profile'), findsOneWidget,
        reason: 'tapping the link should take the user to where they can '
            'actually replace an outdated avatar');
  });

  // Regression coverage: the backend rejects create-submission with
  // "Challenge is not accepting submissions." when the challenge has been
  // paused/closed. Before this fix that fell through to the generic failure
  // branch and showed "Retry Upload", which just re-runs the exact same
  // presign/S3/create-submission sequence against a challenge that is
  // guaranteed to reject it again — an unrecoverable retry loop, which is
  // what was reported as "can't upload videos to the submission properly".
  // The CTA must instead read "Choose Another Challenge" and pop back
  // without attempting another upload.
  testWidgets(
      'a closed-challenge rejection shows Choose Another Challenge instead '
      'of a futile Retry Upload', (tester) async {
    ApiClient.httpClient = MockClient((request) async {
      if (request.method == 'PUT' &&
          request.url.host == 'mock-upload.example') {
        s3PutCalls++;
        return http.Response('', 200);
      }
      if (request.url.path.endsWith('/submissions/presign')) {
        presignCalls++;
        return http.Response(
          jsonEncode({
            'status': 'success',
            'data': {
              'uploadUrl': 'https://mock-upload.example/put',
              'videoId': 'video-$presignCalls',
            },
          }),
          200,
        );
      }
      if (request.method == 'POST' &&
          request.url.path.endsWith('/submissions')) {
        createSubmissionCalls++;
        return http.Response(
          jsonEncode({
            'status': 'fail',
            'message': 'Challenge is not accepting submissions.',
          }),
          400,
        );
      }
      return http.Response(jsonEncode({'status': 'fail'}), 404);
    });

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PreviewScreen(
                    videoPath: videoFile.path,
                    challengeTitle: 'Test Challenge',
                    challengeId: 'challenge-1',
                  ),
                ),
              ),
              child: const Text('Open Preview'),
            ),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('Open Preview'));
    await tester.pumpAndSettle();
    await tester.pump();
    await tester.pump();

    await tester.runAsync(() async {
      await tester.tap(find.text('Submit for Aura Score'));
      await sayYes(tester);
      await until(tester, () => shows('Submissions closed'));
    });
    await tester.pump();

    expect(createSubmissionCalls, 1);
    expect(find.text('Retry Upload'), findsNothing,
        reason: 'a closed challenge can never accept a resubmit of the same '
            'clip, so the generic retry CTA must not show');
    expect(find.text('Submissions closed'), findsOneWidget);
    expect(find.text('Choose Another Challenge'), findsOneWidget);

    await tester.tap(find.text('Choose Another Challenge'));
    await tester.pumpAndSettle();

    expect(find.text('Open Preview'), findsOneWidget,
        reason: 'tapping the CTA should pop back instead of firing another '
            'doomed upload attempt');
    expect(presignCalls, 1);
    expect(s3PutCalls, 1);
    expect(createSubmissionCalls, 1);
  });

  // ADR 026: Android records the front camera un-mirrored while its preview
  // is mirrored, so the review screen looked flipped vs what the user just
  // framed. `mirrored: true` flips playback back; the uploaded file is left
  // alone. Default is false (back camera, gallery pick, iOS).
  Iterable<Transform> horizontalFlipsAround(WidgetTester tester, Finder of) =>
      tester
          .widgetList<Transform>(
              find.ancestor(of: of, matching: find.byType(Transform)))
          .where((t) => t.transform.storage[0] == -1.0);

  testWidgets('mirrored:true flips the review playback horizontally',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: PreviewScreen(
        videoPath: videoFile.path,
        challengeTitle: 'Test Challenge',
        challengeId: 'challenge-1',
        mirrored: true,
      ),
    ));
    await tester.pump();
    await tester.pump();

    final player = find.byType(VideoPlayer);
    expect(player, findsOneWidget);
    final flips = horizontalFlipsAround(tester, player);
    expect(flips, isNotEmpty,
        reason: 'a front-camera take must be mirrored back so the review '
            'matches the selfie-mirrored camera preview');
    expect(flips.every((t) => t.transform.storage[5] == 1.0), isTrue,
        reason: 'horizontal flip only — no vertical flip');
  });

  testWidgets('mirrored defaults to false — playback is not flipped',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: PreviewScreen(
        videoPath: videoFile.path,
        challengeTitle: 'Test Challenge',
        challengeId: 'challenge-1',
      ),
    ));
    await tester.pump();
    await tester.pump();

    final player = find.byType(VideoPlayer);
    expect(player, findsOneWidget);
    expect(horizontalFlipsAround(tester, player), isEmpty);
  });
}

class _FakeVideoPlayerPlatform extends VideoPlayerPlatform {
  int _nextPlayerId = 0;

  @override
  Future<void> init() async {}

  @override
  Future<void> dispose(int playerId) async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    return _nextPlayerId++;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) {
    return Stream.value(VideoEvent(
      eventType: VideoEventType.initialized,
      duration: const Duration(seconds: 5),
      size: const Size(1920, 1080),
    ));
  }

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> play(int playerId) async {}

  @override
  Future<void> pause(int playerId) async {}

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<void> seekTo(int playerId, Duration position) async {}

  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;

  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const SizedBox();
}
