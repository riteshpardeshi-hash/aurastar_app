import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';
import '../../../core/services/analytics_service.dart';
import '../../../core/services/crash_reporter.dart';
import '../../../core/services/api_client.dart';
import '../../../core/services/challenges_service.dart';
import '../../../core/services/upload_queue_service.dart';
import '../../../core/services/videos_service.dart';
import '../../../core/utils/video_aspect_ratio.dart';
import '../../../shared/theme/app_colors.dart';
import '../../challenges/widgets/aura_submitted_popup.dart';
import '../../challenges/widgets/aura_sense_loading_view.dart';
import '../../challenges/widgets/coupons_sheet.dart';
import '../../challenges/screens/post_score_action_screen.dart';
import '../../account/screens/settings_screen.dart';
import '../../account/screens/edit_profile_screen.dart';
import '../../shell/main_shell.dart';
import '../../../core/services/app_config_service.dart';
import '../widgets/scoring_confirm_sheet.dart';

class PreviewScreen extends StatefulWidget {
  final String videoPath;
  final String challengeTitle;
  final String challengeId;

  /// Mirror the playback horizontally so this review screen matches what the
  /// user saw in the (mirrored, selfie-style) camera preview while recording.
  /// Set only for front-camera takes on Android, whose recorded file is
  /// un-mirrored (iOS already records the front camera mirrored). The
  /// uploaded file itself is untouched — the feed still shows the recording
  /// as others' cameras see it. See ADR 026.
  final bool mirrored;

  /// CameraScreen's own route, passed down so a successful submission can
  /// remove it from the stack (see [_PreviewScreenState._doUpload]) — without
  /// this, CameraScreen survives underneath with its already-uploaded
  /// [videoPath] still in [CameraScreen._videoFile], and pressing back from
  /// the result screen lands on a "ready to submit" camera screen for a take
  /// that's already been scored, letting the user resubmit the same video.
  final Route<dynamic>? cameraRoute;

  const PreviewScreen({
    super.key,
    required this.videoPath,
    required this.challengeTitle,
    required this.challengeId,
    this.mirrored = false,
    this.cameraRoute,
  });

  @override
  State<PreviewScreen> createState() => _PreviewScreenState();
}

class _PreviewScreenState extends State<PreviewScreen> {
  static const _purple = Color(0xFF7B2CBF);

  late VideoPlayerController _player;
  bool _playerReady = false;
  bool _isPlaying = false;

  // Upload state
  _UploadState _uploadState = _UploadState.idle;
  double _progress = 0; // 0.0 – 1.0
  Timer? _retryTimer;
  int _retryIntervalSeconds = 5;
  String? _lastError;
  bool _isNetworkError = false;
  // Guards against the auto-retry timer and a manual "Retry Upload" tap
  // both calling _upload() at once: the auto-retry branch awaits
  // hasInternet() before flipping state out of `failed`, and during that
  // gap the Retry button is still visible and tappable. Without this,
  // two concurrent runs could each presign + upload + create a submission
  // (a duplicate), and whichever finished last would clobber
  // _uploadState — so a successful run could get overwritten back to
  // `failed`, leaving the user stuck on an error despite the upload
  // having actually gone through.
  bool _uploadInFlight = false;

  // Asked for while the player reviews the take, so the question opens at once.
  late Future<ScoringAllowance?> _allowance = ChallengesService().fetchScoringAllowance();
  bool _asking = false;

  /// The upload sent for scoring whose answer never came. A retry sends this one again: the server
  /// scores a video once, so a slow answer can't use a second of the day's scorings. Kept in the
  /// upload queue too, so it outlives this screen and the app.
  String? _unansweredVideoId;

  Future<void> _saveForLater({String? videoId}) => UploadQueueService.save(
        videoPath: widget.videoPath,
        challengeId: widget.challengeId,
        challengeTitle: widget.challengeTitle,
        mirrored: widget.mirrored,
        videoId: videoId ?? _unansweredVideoId,
      );

  @override
  void initState() {
    super.initState();
    _allowance;
    _player = VideoPlayerController.file(File(widget.videoPath))
      ..initialize().then((_) {
        if (!mounted) return;
        setState(() => _playerReady = true);
        _player.play();
        _player.setLooping(true);
        setState(() => _isPlaying = true);
      });
    _player.addListener(() {
      if (mounted) setState(() => _isPlaying = _player.value.isPlaying);
    });
  }

  bool _auraSenseArtPrecached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // AuraSenseLoadingView / AuraSubmittedPopup's "analysing" screen both
    // show this same large (4325x7721) diamond image the moment upload
    // starts. Left to Image.asset's normal lazy decode, it stayed blank for
    // a visible beat after the screen appeared while the percent counter
    // and trivia — which start animating immediately — were already moving,
    // making the diamond look like it "comes in late". Warming the decode
    // now, while the user is still reviewing the clip (well before Submit),
    // means it's already cached by the time either screen needs it.
    if (!_auraSenseArtPrecached) {
      _auraSenseArtPrecached = true;
      precacheImage(
        const AssetImage('assets/images/analysing/Asset 132.png'),
        context,
      );
    }
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _player.dispose();
    super.dispose();
  }

  // ── Upload ──────────────────────────────────────────────────────────────────

  void _startAutoRetry() {
    _retryTimer?.cancel();
    _retryIntervalSeconds = 5;
    _retryTimer = Timer.periodic(
      Duration(seconds: _retryIntervalSeconds),
      (_) async {
        if (_uploadState != _UploadState.failed) {
          _retryTimer?.cancel();
          return;
        }
        final online = await UploadQueueService.hasInternet();
        if (online && mounted && _uploadState == _UploadState.failed) {
          _retryTimer?.cancel();
          _upload(isAutoRetry: true);
        } else {
          // Exponential backoff: 5 → 10 → 20 → 30s cap
          _retryIntervalSeconds = (_retryIntervalSeconds * 2).clamp(5, 30);
          _retryTimer?.cancel();
          _startAutoRetry();
        }
      },
    );
  }

  /// Submit: asks first, because a scoring is one of the day's few. Retries don't ask again.
  Future<void> _submit() async {
    if (_asking) return;
    _asking = true;
    try {
      final saved = await UploadQueueService.getPending();
      if (saved?.videoPath == widget.videoPath) _unansweredVideoId = saved?.videoId;
      // Asked already, and perhaps scored already: only its answer is missing.
      if (_unansweredVideoId != null) {
        if (mounted) unawaited(_upload());
        return;
      }
      Future<ScoringAllowance?> ask() =>
          _allowance.timeout(const Duration(seconds: 3), onTimeout: () => null);
      var allowance = await ask();
      // Midnight passed while the take was on screen: a new day, new scorings.
      if (allowance != null && !allowance.resetsAt.isAfter(DateTime.now())) {
        _allowance = ChallengesService().fetchScoringAllowance();
        allowance = await ask();
      }
      if (!mounted) return;
      _player.pause();
      final yes = await confirmScoring(context, allowance);
      if (allowance?.left == 0) await _saveForLater(); // the home screen offers it again
      if (yes && mounted) unawaited(_upload());
    } finally {
      _asking = false;
    }
  }

  Future<void> _upload({bool isAutoRetry = false}) async {
    if (_uploadInFlight) return;
    _uploadInFlight = true;
    try {
      await _doUpload(isAutoRetry: isAutoRetry);
    } finally {
      _uploadInFlight = false;
    }
  }

  Future<void> _doUpload({bool isAutoRetry = false}) async {
    await _saveForLater(); // leaving or closing the app from here on must not lose the take
    final online = await UploadQueueService.hasInternet();
    if (!mounted) return;
    if (!online) {
      setState(() {
        _uploadState = _UploadState.failed;
        _isNetworkError = true;
        _lastError = null;
      });
      _startAutoRetry();
      if (!isAutoRetry && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                "Can't reach Aura right now. We'll retry automatically."),
            duration: Duration(seconds: 4),
          ),
        );
      }
      return;
    }

    _retryTimer?.cancel();
    setState(() {
      _uploadState = _UploadState.uploading;
      _progress = 0;
    });

    var stage = 'presign';
    var videoId = _unansweredVideoId;
    final uploadWatch = Stopwatch()..start();
    try {
      final service = ChallengesService();
      AnalyticsService().logUploadStarted(widget.challengeId,
          fileSizeBytes: await File(widget.videoPath).length());

      if (videoId == null) {
        // Step 1: get presigned S3 URL + claim an unclaimed Video placeholder
        final presign = await service.presignSubmission(widget.challengeId);
        final uploadUrl = presign['uploadUrl'] as String;
        videoId = presign['videoId'] as String;

        // Step 2: upload directly to S3
        stage = 'upload';
        await ApiClient().uploadToS3(
          uploadUrl,
          File(widget.videoPath),
          onProgress: (p) {
            if (mounted) setState(() => _progress = p * 0.9);
          },
        );
        // Left during the upload: the take is saved, and may already be on its way again.
        if (!mounted) return;
      }

      // Step 3: create submission record + get AI score — claims the
      // presigned Video placeholder by videoId (ADR 036), not by S3 key.
      // This call runs content-safety, face verification, and rubric
      // scoring synchronously server-side and can legitimately take up to
      // _scoringTimeout (90s) — swap to the full-screen "Aura Sense"
      // animation for this wait instead of leaving the progress bar frozen
      // at 95% with no explanation of what's happening.
      AnalyticsService().logUploadSucceeded(widget.challengeId,
          durationMs: uploadWatch.elapsedMilliseconds);
      stage = 'submission';
      await _saveForLater(videoId: videoId);
      if (mounted) {
        setState(() => _uploadState = _UploadState.scoring);
        _player.pause();
      }
      final result =
          await service.createSubmission(widget.challengeId, videoId);
      final submission = result.submission;
      _unansweredVideoId = null;

      await UploadQueueService.clear(videoPath: widget.videoPath);
      // The uploaded file itself stays un-mirrored (ADR 026), but nothing in
      // the /profile/videos response says so — record it locally, keyed by
      // this video's id, so My Videos / the video detail screen can flip
      // playback the same way this review screen just did.
      if (widget.mirrored) await VideosService.markMirrored(videoId);
      AnalyticsService().logSubmissionUploaded(widget.challengeId);
      _logScoringOutcome(submission, result.levelUp);

      if (!mounted) return;
      setState(() => _uploadState = _UploadState.done);

      final submissionId = submission['_id'] as String? ?? '';

      final action = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        barrierColor: Colors.black.withValues(alpha: 0.85),
        builder: (_) => AuraSubmittedPopup(
          submissionId: submissionId,
          challengeTitle: widget.challengeTitle,
          challengeId: widget.challengeId,
          initialResult: submission,
        ),
      );

      if (!mounted) return;

      // Any coupons this submission won (level-up + leaderboard offers) are
      // worth pausing the flow for — show them before routing on, wherever
      // the flow goes next. The same coupons also live permanently on
      // RewardsScreen.
      // Skipped when an admin has switched coupons off (ADR 119) — the backend grants
      // none then, this is just belt and braces for an in-flight switch.
      if (result.coupons.isNotEmpty && AppConfigService.instance.couponsEnabled.value) {
        await showCouponsSheet(context, result.coupons);
        if (!mounted) return;
      }

      switch (postSubmitDestination(action, submission)) {
        case PostSubmitDestination.retake:
          // CameraScreen pushed this screen (not a replacement), so it's
          // still alive underneath — pop back to it for another take of the
          // same challenge instead of pushing a fresh camera session.
          Navigator.of(context).pop();
          return;
        case PostSubmitDestination.exitFlow:
          // The AI couldn't score this attempt (status 'failed' → ai_error).
          // There's no result to show and nothing to act on — the popup
          // already told the user an admin will review it. Routing into
          // PostScoreActionScreen (a results screen) would strand them there
          // with no score card and no way back, so leave the capture flow.
          _exitCaptureFlow();
          return;
        case PostSubmitDestination.showResult:
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => PostScoreActionScreen(
                submissionId: submissionId,
                challengeTitle: widget.challengeTitle,
                challengeId: widget.challengeId,
                submissionData: submission,
              ),
            ),
          );
          // Also drop CameraScreen from the stack — otherwise it survives
          // underneath, still holding this now-submitted take, and backing
          // out of the result screen would land on a camera screen that
          // looks ready to submit the same video again.
          final cameraRoute = widget.cameraRoute;
          if (cameraRoute != null && cameraRoute.isActive) {
            Navigator.of(context).removeRoute(cameraRoute);
          }
      }
    } catch (e, st) {
      if (e is! SocketException &&
          e is! TimeoutException &&
          e is! http.ClientException &&
          e is! String) {
        // Not a network problem or a server-worded rejection — an unexpected
        // error in the upload path worth seeing in Crashlytics.
        CrashReporter.recordError(e, st, reason: 'upload failed ($stage)');
      }
      AnalyticsService().logUploadFailed(
        widget.challengeId,
        stage: stage,
        reason: e is TimeoutException
            ? 'timeout'
            : (e is SocketException || e is http.ClientException)
                ? 'network'
                : e is String
                    ? 'rejected'
                    : 'other',
      );
      debugPrint('[Upload] failed: $e\n$st');
      final alreadyIn = _unansweredVideoId != null && '$e'.contains('already been submitted');
      if (alreadyIn || '$e'.contains('Invalid video ID')) {
        _unansweredVideoId = null;
      } else if (stage == 'submission') {
        // It may have been scored, also when the server answered with an error: a new upload would
        // use another of the day's tries.
        _unansweredVideoId = videoId;
      }
      // Left before scoring began: it was saved then, and a newer try may own the queue now.
      if (!mounted && stage != 'submission') return;
      await (alreadyIn ? UploadQueueService.clear(videoPath: widget.videoPath) : _saveForLater());
      if (!mounted) return;
      if (alreadyIn) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This take was already sent. See it in My Videos.')),
        );
        _exitCaptureFlow();
        return;
      }
      // A dropped/stalled connection can surface as any of these — not just
      // SocketException — depending on which step (presign, S3 PUT, or
      // create-submission) it hit. Misclassifying it as a server error meant
      // showing the raw exception string with no auto-retry instead of the
      // friendly "we'll retry automatically" flow.
      final isNetworkError =
          e is SocketException ||
          e is TimeoutException ||
          e is http.ClientException ||
          '$e'.contains('still being scored'); // asking again gets its result
      setState(() {
        _uploadState = _UploadState.failed;
        _isNetworkError = isNetworkError;
        _lastError = _describeError(e);
      });
      // Only auto-retry connectivity failures — server-rejected requests
      // (e.g. incomplete profile) will just fail the same way again.
      if (isNetworkError) _startAutoRetry();
    }
  }

  void _logScoringOutcome(
      Map<String, dynamic> submission, Map<String, dynamic>? levelUp) {
    final a = AnalyticsService();
    final points = (submission['auraPoints'] as num?)?.toInt() ?? 0;
    a.logSubmissionStatus(
      challengeId: widget.challengeId,
      status: submissionStatusFromApi(submission),
      score: (submission['aiScore'] as num?)?.toInt() ?? 0,
      points: points,
    );
    if (points > 0) {
      a.logPointsAwarded(challengeId: widget.challengeId, amount: points);
    }
    if (levelUp != null) {
      final to = levelUp['toLevel'] ?? levelUp['level'] ?? levelUp['newLevel'];
      a.logLevelUp(toLevel: to is num ? to.toInt() : null);
    }
  }

  String _describeError(Object e) {
    final text = e.toString();
    return text.startsWith('Exception: ') ? text.substring(11) : text;
  }

  // The backend rejects uploads with this message when the user's profile
  // is missing country/city/interests — a distinct fix (finish onboarding),
  // not something a plain retry will resolve.
  bool get _isProfileIncomplete {
    final text = (_lastError ?? '').toLowerCase();
    return text.contains('onboarding') ||
        (text.contains('profile') && text.contains('complete'));
  }

  // The backend rejects the submission with this message when the challenge
  // itself was never assigned a scoring rubric (an admin/data setup gap) —
  // nothing to do with the recorded video, and retrying just fails the same
  // way again since there's nothing on the client to fix.
  bool get _isMissingRubric {
    final text = (_lastError ?? '').toLowerCase();
    return text.contains('no scoring rubric');
  }

  // The backend rejects the submission with this message when the face in
  // the video doesn't match the user's profile photo — retrying uploads the
  // same clip and fails identically, so send the user back to record a new
  // take instead of a futile "Retry Upload".
  bool get _isFaceMismatch {
    final text = (_lastError ?? '').toLowerCase();
    return text.contains('face verification');
  }

  // The backend rejects the submission when the challenge has been paused
  // or closed (by its creator or an admin) — a challenge-state problem, not
  // a video problem. Retrying hits the same rejection every time, so this
  // needs the same "send the user elsewhere" treatment as a missing rubric,
  // not a "Retry Upload" button.
  bool get _isChallengeNotAccepting {
    final text = (_lastError ?? '').toLowerCase();
    return text.contains('not accepting submissions');
  }

  // The day's scorings are used up (backend ADR 201): retrying can't help before midnight.
  bool get _isDailyLimit => (_lastError ?? '').toLowerCase().contains('daily scoring limit');

  // The lost answer's scoring still runs (backend ADR 201); the auto-retry gets its result.
  bool get _isStillScoring => (_lastError ?? '').contains('still being scored');

  // ── Build ───────────────────────────────────────────────────────────────────

  // Leave the whole capture flow (this screen + the CameraScreen underneath)
  // and land on the Dashboard. Used both when the user gives up on a slow
  // score — the request keeps running server-side, and _doUpload's
  // `if (!mounted) return;` guards make it safe to abandon; the result shows
  // up next time they check their profile — and when the AI couldn't score
  // the attempt at all (ai_error), which has no result screen to show.
  void _exitCaptureFlow() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const MainShell()),
      (route) => false,
    );
  }

  // The phone's Back waits for the score (90 s at most): leaving then could send the take twice.
  // Never for the upload, which can hang on a dead network.
  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _uploadState != _UploadState.scoring,
        child: _screen(context),
      );

  Widget _screen(BuildContext context) {
    if (_uploadState == _UploadState.scoring) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: AuraSenseLoadingView(onGiveUp: _exitCaptureFlow),
      );
    }
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: _uploadState == _UploadState.uploading
                        ? null
                        : () => Navigator.pop(context),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.arrow_back_rounded,
                          color: Colors.white, size: 20),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.challengeTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Video preview
            Expanded(
              child: _playerReady
                  ? GestureDetector(
                      onTap: () {
                        _isPlaying ? _player.pause() : _player.play();
                      },
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          AspectRatio(
                            aspectRatio: portraitPreviewAspectRatio(_player.value),
                            child: widget.mirrored
                                ? Transform.scale(
                                    scaleX: -1,
                                    child: VideoPlayer(_player),
                                  )
                                : VideoPlayer(_player),
                          ),
                          if (!_isPlaying)
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.50),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.play_arrow_rounded,
                                  color: Colors.white, size: 30),
                            ),
                        ],
                      ),
                    )
                  : const Center(
                      child: CircularProgressIndicator(color: _purple)),
            ),

            // Bottom section
            _buildBottom(),
          ],
        ),
      ),
    );
  }

  Widget _buildBottom() {
    switch (_uploadState) {
      case _UploadState.idle:
        return _idleControls();
      case _UploadState.uploading:
        return _uploadingView();
      // build() returns the full-screen AuraSenseLoadingView before ever
      // reaching _buildBottom() for this state.
      case _UploadState.scoring:
      case _UploadState.failed:
        return _failedView();
      case _UploadState.done:
        return const SizedBox.shrink();
    }
  }

  // Idle — Submit / Retake buttons
  Widget _idleControls() => Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Looks good?',
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.55), fontSize: 13),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      height: 52,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.15)),
                      ),
                      child: const Center(
                        child: Text('Retake',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: GestureDetector(
                    onTap: _submit,
                    child: Container(
                      height: 52,
                      decoration: BoxDecoration(
                        color: _purple,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: _purple.withValues(alpha: 0.45),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          )
                        ],
                      ),
                      child: const Center(
                        child: Text('Submit for Aura Score',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );

  // Uploading — progress bar with %
  Widget _uploadingView() => Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Uploading…',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${(_progress * 100).toInt()}%',
                  style: const TextStyle(
                    color: _purple,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: _progress,
                backgroundColor: Colors.white.withValues(alpha: 0.12),
                valueColor: const AlwaysStoppedAnimation(_purple),
                minHeight: 6,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Keep app open • Failed upload = no attempt lost',
              style: TextStyle(
                  color: AppColors.textFaint, fontSize: 12),
            ),
          ],
        ),
      );

  // Failed — retry button, local file preserved. Auto-retry only applies
  // to connectivity failures; server-rejected requests show the real reason.
  Widget _failedView() => Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                    _isChallengeNotAccepting
                        ? Icons.pause_circle_outline_rounded
                        : _isMissingRubric
                            ? Icons.rule_folder_outlined
                            : _isDailyLimit || _isStillScoring
                            ? Icons.hourglass_bottom_rounded
                            : _isNetworkError
                                ? Icons.wifi_off_rounded
                                : Icons.error_outline_rounded,
                    color: (_isMissingRubric || _isChallengeNotAccepting || _isDailyLimit || _isStillScoring)
                        ? Colors.amber
                        : Colors.redAccent,
                    size: 18),
                const SizedBox(width: 8),
                Text(
                    _isChallengeNotAccepting
                        ? 'Submissions closed'
                        : _isMissingRubric
                            ? 'Challenge not ready'
                            : _isDailyLimit
                            ? 'Daily limit reached'
                            : _isStillScoring
                            ? 'Still scoring your take'
                            : 'Upload failed',
                    style: TextStyle(
                        color: (_isMissingRubric || _isChallengeNotAccepting || _isDailyLimit || _isStillScoring)
                            ? Colors.amber
                            : Colors.redAccent,
                        fontSize: 14,
                        fontWeight: FontWeight.w700)),
                if (_isNetworkError) ...[
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          color: Colors.amber.withValues(alpha: 0.35)),
                    ),
                    child: const Text('Auto-retry on',
                        style: TextStyle(
                            color: Colors.amber,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _isChallengeNotAccepting
                  ? 'This challenge isn\'t accepting submissions right now. Your video wasn\'t the problem — please try a different challenge instead.'
                  : _isMissingRubric
                  ? 'This challenge hasn\'t been set up for scoring yet. Your video wasn\'t the problem — please try a different challenge instead.'
                  : _isStillScoring
                      ? "Your video is in. We'll check for the score again by ourselves."
                  : _isNetworkError
                      ? "Your video is saved. We'll retry automatically once we can reach Aura again."
                      // The raw backend message just states the mismatch,
                      // not what to do about it. Since retrying the same
                      // clip fails identically (see _isFaceMismatch), tell
                      // the user the two things that actually change the
                      // outcome: reframe the shot, or fix a stale avatar.
                      : _isFaceMismatch
                          ? 'Make sure you\'re clearly visible, well-lit, and the only '
                              'person in frame. If your profile photo is old or doesn\'t '
                              'look like you anymore, update it below.'
                          : (_lastError ??
                              'Something went wrong. Please try again.'),
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.55), fontSize: 12),
            ),
            if (_isFaceMismatch) ...[
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const EditProfileScreen()),
                ),
                child: const Text(
                  'Update profile photo',
                  style: TextStyle(
                    color: _purple,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
            if (_isNetworkError && !_isStillScoring && _lastError != null) ...[
              const SizedBox(height: 6),
              Text(
                _lastError!,
                style: TextStyle(
                    color: AppColors.textFaint, fontSize: 10),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: 16),
            // A face-verification failure has only one button-worthy action —
            // record a new take. Re-uploading the same clip fails identically,
            // and the stale-avatar remedy is the "Update profile photo" link
            // above. So show a single button here instead of two that both
            // read "Retake" and both just popped back to the camera.
            if (_isFaceMismatch)
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.redAccent,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.redAccent.withValues(alpha: 0.40),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      )
                    ],
                  ),
                  child: const Center(
                    child: Text('Retake',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700)),
                  ),
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        height: 52,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.07),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: Colors.white.withValues(alpha: 0.15)),
                        ),
                        child: const Center(
                          child: Text('Retake',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: GestureDetector(
                      onTap: _isProfileIncomplete
                          ? () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => const SettingsScreen()),
                              )
                          // A missing rubric or a paused/closed challenge are
                          // both challenge-state problems, not something a
                          // retry can fix — send the user back instead of
                          // re-running the same failing upload.
                          : (_isMissingRubric || _isChallengeNotAccepting || _isDailyLimit)
                              ? () => Navigator.pop(context)
                              : _upload,
                      child: Container(
                        height: 52,
                        decoration: BoxDecoration(
                          color: (_isMissingRubric || _isChallengeNotAccepting || _isDailyLimit)
                              ? Colors.amber
                              : Colors.redAccent,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: (_isMissingRubric || _isChallengeNotAccepting || _isDailyLimit
                                      ? Colors.amber
                                      : Colors.redAccent)
                                  .withValues(alpha: 0.40),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            )
                          ],
                        ),
                        child: Center(
                          child: Text(
                              _isProfileIncomplete
                                  ? 'Complete Your Profile'
                                  : _isDailyLimit
                                  ? 'Got it'
                                  : (_isMissingRubric || _isChallengeNotAccepting)
                                      ? 'Choose Another Challenge'
                                      : 'Retry Upload',
                              style: TextStyle(
                                  color: (_isMissingRubric || _isChallengeNotAccepting || _isDailyLimit)
                                      ? Colors.black87
                                      : Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      );
}

enum _UploadState { idle, uploading, scoring, failed, done }

/// Where the capture flow goes once [AuraSubmittedPopup] closes.
enum PostSubmitDestination { retake, exitFlow, showResult }

/// Pure routing decision for after the result popup is dismissed.
///
/// - `retry` popup action → back to the camera for another take.
/// - a submission the AI couldn't score (`status: failed` → `ai_error`, or any
///   status outside the documented enum) → leave the flow: there's no result
///   to show, and `PostScoreActionScreen` has no working exit for a scoreless
///   submission (no score card, no CTA — only an easily-missed AppBar `×`).
/// - anything else (a real `approved` / `rejected` verdict) → the result screen.
PostSubmitDestination postSubmitDestination(
  String? popupAction,
  Map<String, dynamic> submission,
) {
  if (popupAction == 'retry') return PostSubmitDestination.retake;
  if (submissionStatusFromApi(submission) == 'ai_error') {
    return PostSubmitDestination.exitFlow;
  }
  return PostSubmitDestination.showResult;
}
