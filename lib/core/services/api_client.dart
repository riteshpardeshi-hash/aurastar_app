import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';
import 'analytics_service.dart';
import 'screen_cache.dart';
import 'creator_page_service.dart';
import '../../features/arcade/services/arcade_progress_service.dart';

class ApiClient {
  static final ApiClient _instance = ApiClient._();
  factory ApiClient() => _instance;
  ApiClient._();

  // iOS: the plugin's default keeps Keychain items readable only while the phone is
  // unlocked. iOS wakes the app in the background for push notifications (also with the
  // phone locked); every token read then failed, the boot screen found "no session"
  // and showed the login screen, so the user came back to find themselves logged out.
  // After-first-unlock keeps the tokens readable in the background, still on this
  // device only (never synced or restored to another phone). The plugin moves existing
  // items to it on their next write, so nobody is logged out by the change.
  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  );
  static const _kAccess = 'api_access_token';
  static const _kRefresh = 'api_refresh_token';
  static const _kUserId = 'api_user_id';

  // Overridable so tests can simulate a platform channel that never
  // responds, without waiting on a real hang.
  @visibleForTesting
  static Future<String?> Function(String key) secureRead =
      (key) => _storage.read(key: key);

  // Some devices' secure-storage backends (e.g. a corrupted Android
  // Keystore entry after an OS update) have been observed to leave a read
  // call awaiting forever with no error. isLoggedIn() is the very first
  // thing main.dart's boot screen awaits before anything else can render,
  // so an unbounded read there left affected users stuck there permanently
  // with no path forward. Originally this timeout was applied only to
  // isLoggedIn()'s own read, but the boot screen's post-login routing reads
  // accessToken/userId again right after (via ApiClient().userId and
  // getProfile()'s auth header) — on the same flaky device those hang too,
  // reproducing the identical stuck-forever symptom one call later. All
  // three getters below now share this bound so no secure-storage read in
  // the boot path can hang indefinitely; worst case is being dropped back
  // to the login screen (recoverable) instead of a dead app (not).
  @visibleForTesting
  static Duration storageTimeout = const Duration(seconds: 5);

  // Overridable so tests can substitute a package:http/testing.dart
  // MockClient instead of hitting the network.
  @visibleForTesting
  static http.Client httpClient = http.Client();

  // Fired when an authenticated call gets a 401 and the refresh token can't
  // salvage it — i.e. the session is genuinely dead (expired/revoked), not a
  // transient network blip. A 401 only happens after the backend was
  // actually reached, so this can never be confused with connectivity
  // failures. Callers used to swallow this into a generic null/error and
  // leave the user stuck on a dead screen with no valid credentials to
  // retry with; listening for this and routing back to login is the only
  // way out.
  static final _sessionExpired = StreamController<void>.broadcast();
  static Stream<void> get onSessionExpired => _sessionExpired.stream;

  // No timeout meant a stalled connection (common on flaky mobile networks)
  // left callers awaiting forever — e.g. Future.wait([...]) in
  // MyAccountScreen._loadAll() never resolving, so the screen stayed stuck
  // on its loading spinner permanently instead of failing gracefully into
  // the try/catch every service method already has.
  static const _timeout = Duration(seconds: 15);

  // A field report from a device with this exact corrupted-Keystore symptom
  // showed the boot screen frozen on this read for 280+ seconds *with the
  // Dart event loop provably still alive* (an unrelated on-screen ticker
  // kept counting throughout) — proving the 5s .timeout() below never even
  // fired. A Future.timeout() only guards against slowness; it does nothing
  // if the underlying call throws instead of hanging, and a corrupted
  // Android Keystore entry is documented to make FlutterSecureStorage.read()
  // throw a PlatformException on some devices rather than hang. With no
  // catch anywhere in the chain, that exception silently killed the boot
  // sequence's async execution. Both failure modes (slow, and outright
  // erroring) must be treated the same way: no token found.
  Future<String?> _boundedRead(String key) async {
    try {
      return await secureRead(key).timeout(storageTimeout, onTimeout: () => null);
    } catch (_) {
      return null;
    }
  }

  Future<String?> get accessToken => _boundedRead(_kAccess);
  Future<String?> get refreshToken => _boundedRead(_kRefresh);
  Future<String?> get userId => _boundedRead(_kUserId);

  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    required String userId,
  }) async {
    await Future.wait([
      _storage.write(key: _kAccess, value: accessToken),
      _storage.write(key: _kRefresh, value: refreshToken),
      _storage.write(key: _kUserId, value: userId),
    ]);
    AnalyticsService().setUserId(userId);
  }

  Future<void> clearSession() async {
    await _clearSession();
  }

  Future<List<void>> _clearSession() {
    // Any session teardown — explicit logout, logout-all, or a forced 401
    // sign-out — must also drop cached per-user screen data so the next
    // account to sign in never briefly sees the previous user's profile,
    // leaderboard position, etc.
    ScreenCache.clear();
    CreatorPageService.invalidateCreatorCache();
    AnalyticsService().setUserId(null);
    return Future.wait([
      _storage.deleteAll(),
      // Arcade bests, streak and unsent runs are saved on the phone: the next account must
      // not inherit them.
      ArcadeProgressService.clearForSignOut(),
    ]);
  }

  static const _kInstallMarker = 'install_marker_v1';

  // iOS Keychain items survive an app uninstall (SharedPreferences does not),
  // so a reinstalled build used to find the previous install's tokens and
  // skip login. SharedPreferences is wiped with the app, so a missing marker
  // means this is a fresh install: drop any leftover secure-storage session
  // before the boot screen checks for one. Must run before isLoggedIn().
  Future<void> clearStaleSessionOnFreshInstall() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_kInstallMarker) ?? false) return;
      await _storage.deleteAll().timeout(storageTimeout);
      await prefs.setBool(_kInstallMarker, true);
    } catch (_) {
      // Best effort; never block boot on storage trouble.
    }
  }

  Future<bool> isLoggedIn() async {
    final token = await accessToken;
    return token != null && token.isNotEmpty;
  }

  Map<String, String> get _baseHeaders => const {
        'Content-Type': 'application/json',
        // Bypass the ngrok free-tier interstitial HTML page so API calls
        // get JSON back while baseUrl points at an ngrok tunnel. Ignored by
        // any non-ngrok backend, so it's safe to leave set.
        'ngrok-skip-browser-warning': 'true',
      };

  Future<Map<String, String>> _authedHeaders() async {
    final token = await accessToken;
    return {
      ..._baseHeaders,
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Uri _uri(String path) => Uri.parse('${ApiConfig.baseUrl}$path');

  Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body, {
    bool auth = false,
    // Overridable per-call: most POSTs are ordinary CRUD and fit well
    // within _timeout, but a few (e.g. create-submission) are documented as
    // running a synchronous multi-step AI pipeline server-side and need
    // more room before a slow-but-legitimate response gets misread as a
    // dead connection.
    Duration? timeout,
  }) async {
    final effectiveTimeout = timeout ?? _timeout;
    var headers = auth ? await _authedHeaders() : _baseHeaders;
    debugPrint('[API] POST ${ApiConfig.baseUrl}$path');
    debugPrint('[API] Body: ${jsonEncode(body)}');
    var res = await httpClient
        .post(_uri(path), headers: headers, body: jsonEncode(body))
        .timeout(effectiveTimeout);
    debugPrint('[API] ${res.statusCode} ${res.body}');
    if (_needsRefresh(res) && auth && await _tryRefresh()) {
      headers = await _authedHeaders();
      res = await httpClient
          .post(_uri(path), headers: headers, body: jsonEncode(body))
          .timeout(effectiveTimeout);
      debugPrint('[API] Retry ${res.statusCode} ${res.body}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> patch(
    String path,
    Map<String, dynamic> body,
  ) async {
    var headers = await _authedHeaders();
    debugPrint('[API] PATCH ${ApiConfig.baseUrl}$path');
    debugPrint('[API] Body: ${jsonEncode(body)}');
    var res = await httpClient
        .patch(_uri(path), headers: headers, body: jsonEncode(body))
        .timeout(_timeout);
    debugPrint('[API] ${res.statusCode} ${res.body}');
    if (_needsRefresh(res) && await _tryRefresh()) {
      headers = await _authedHeaders();
      res = await httpClient
          .patch(_uri(path), headers: headers, body: jsonEncode(body))
          .timeout(_timeout);
      debugPrint('[API] Retry ${res.statusCode} ${res.body}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> put(
    String path,
    Map<String, dynamic> body,
  ) async {
    var headers = await _authedHeaders();
    debugPrint('[API] PUT ${ApiConfig.baseUrl}$path');
    debugPrint('[API] Body: ${jsonEncode(body)}');
    var res = await httpClient
        .put(_uri(path), headers: headers, body: jsonEncode(body))
        .timeout(_timeout);
    debugPrint('[API] ${res.statusCode} ${res.body}');
    if (_needsRefresh(res) && await _tryRefresh()) {
      headers = await _authedHeaders();
      res = await httpClient
          .put(_uri(path), headers: headers, body: jsonEncode(body))
          .timeout(_timeout);
      debugPrint('[API] Retry ${res.statusCode} ${res.body}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> get(String path, {bool auth = false}) async {
    var headers = auth ? await _authedHeaders() : _baseHeaders;
    debugPrint('[API] GET ${ApiConfig.baseUrl}$path');
    var res =
        await httpClient.get(_uri(path), headers: headers).timeout(_timeout);
    debugPrint('[API] ${res.statusCode} ${res.body}');
    if (_needsRefresh(res) && auth && await _tryRefresh()) {
      headers = await _authedHeaders();
      res =
          await httpClient.get(_uri(path), headers: headers).timeout(_timeout);
      debugPrint('[API] Retry ${res.statusCode} ${res.body}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  // Binary GET (e.g. an .xlsx export) — every other method above assumes a
  // JSON body and blindly `jsonDecode`s it, which would throw on raw bytes.
  // Same 401-retry-once + timeout shape as [get]; a non-200 response is
  // assumed to carry a JSON error envelope (the shape every other endpoint
  // in this backend uses for errors), so its `message` is surfaced the same
  // way callers already expect.
  Future<Uint8List> getBytes(String path, {bool auth = false}) async {
    var headers = auth ? await _authedHeaders() : _baseHeaders;
    debugPrint('[API] GET(bytes) ${ApiConfig.baseUrl}$path');
    var res =
        await httpClient.get(_uri(path), headers: headers).timeout(_timeout);
    debugPrint('[API] ${res.statusCode} (${res.bodyBytes.length} bytes)');
    if (_needsRefresh(res) && auth && await _tryRefresh()) {
      headers = await _authedHeaders();
      res =
          await httpClient.get(_uri(path), headers: headers).timeout(_timeout);
      debugPrint('[API] Retry ${res.statusCode} (${res.bodyBytes.length} bytes)');
    }
    if (res.statusCode != 200) {
      try {
        final body = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        throw Exception(body['message'] as String? ?? 'Request failed (${res.statusCode})');
      } on FormatException {
        throw Exception('Request failed (${res.statusCode})');
      }
    }
    return res.bodyBytes;
  }

  /// Like [get]/[post]/[patch] but also returns the HTTP status code, for
  /// endpoints where the code itself matters (AI Ads: 402 = not enough
  /// credits, 409 = the price changed / the campaign isn't live). Always
  /// authenticated; retries once after a 401 refresh, same as the others.
  Future<ApiResponse> send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Duration? timeout,
  }) async {
    Future<http.Response> once() async {
      final headers = await _authedHeaders();
      final uri = _uri(path);
      final encoded = body == null ? null : jsonEncode(body);
      final t = timeout ?? _timeout;
      return switch (method) {
        'GET' => httpClient.get(uri, headers: headers).timeout(t),
        'POST' => httpClient.post(uri, headers: headers, body: encoded ?? '{}').timeout(t),
        'PATCH' => httpClient.patch(uri, headers: headers, body: encoded ?? '{}').timeout(t),
        'PUT' => httpClient.put(uri, headers: headers, body: encoded ?? '{}').timeout(t),
        'DELETE' => httpClient.delete(uri, headers: headers).timeout(t),
        _ => throw ArgumentError('Unsupported method $method'),
      };
    }

    debugPrint('[API] $method ${ApiConfig.baseUrl}$path');
    var res = await once();
    debugPrint('[API] ${res.statusCode} ${res.body}');
    if (_needsRefresh(res) && await _tryRefresh()) {
      res = await once();
      debugPrint('[API] Retry ${res.statusCode} ${res.body}');
    }
    Map<String, dynamic> decoded;
    try {
      decoded = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body) as Map<String, dynamic>;
    } on FormatException {
      decoded = {'status': 'error', 'message': 'Unexpected response (${res.statusCode})'};
    }
    return ApiResponse(res.statusCode, decoded);
  }

  Future<Map<String, dynamic>> delete(String path, {bool auth = false}) async {
    var headers = auth ? await _authedHeaders() : _baseHeaders;
    debugPrint('[API] DELETE ${ApiConfig.baseUrl}$path');
    var res = await httpClient
        .delete(_uri(path), headers: headers)
        .timeout(_timeout);
    debugPrint('[API] ${res.statusCode} ${res.body}');
    if (_needsRefresh(res) && auth && await _tryRefresh()) {
      headers = await _authedHeaders();
      res = await httpClient
          .delete(_uri(path), headers: headers)
          .timeout(_timeout);
      debugPrint('[API] Retry ${res.statusCode} ${res.body}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  // No overall cap here — legitimately slow (but still moving) uploads on a
  // weak connection shouldn't be killed mid-transfer. Instead this is an
  // *idle* timeout: it resets on every chunk actually written, so it only
  // fires when the connection has genuinely stalled (e.g. dropped mid-
  // upload), turning what used to be an indefinite hang — the "Uploading…"
  // screen has no cancel/retry button — into a caught exception the caller
  // can recover from.
  static const _uploadIdleTimeout = Duration(seconds: 20);

  Future<void> uploadToS3(
    String uploadUrl,
    File file, {
    void Function(double progress)? onProgress,
    String contentType = 'video/mp4',
  }) async {
    final fileLength = await file.length();
    final request = http.StreamedRequest('PUT', Uri.parse(uploadUrl));
    request.headers['Content-Type'] = contentType;
    request.contentLength = fileLength;

    Timer? idleTimer;
    void armIdleTimer() {
      idleTimer?.cancel();
      idleTimer = Timer(_uploadIdleTimeout, () {
        request.sink.addError(TimeoutException(
            'Upload stalled — no data sent for ${_uploadIdleTimeout.inSeconds}s'));
      });
    }

    int sent = 0;
    armIdleTimer();
    final sub = file.openRead().listen(
      (chunk) {
        request.sink.add(chunk);
        sent += chunk.length;
        if (fileLength > 0) onProgress?.call(sent / fileLength);
        armIdleTimer();
      },
      onDone: () {
        idleTimer?.cancel();
        request.sink.close();
      },
      onError: (Object e) {
        idleTimer?.cancel();
        request.sink.addError(e);
      },
    );

    try {
      final response = await httpClient.send(request);
      if (response.statusCode != 200 && response.statusCode != 204) {
        throw Exception('S3 upload failed: ${response.statusCode}');
      }
    } finally {
      idleTimer?.cancel();
      await sub.cancel();
    }
  }

  // The backend rotates refresh tokens on every use (single-use — the
  // submitted token is revoked immediately, see docs/api/openapi.yaml on
  // /auth/refresh). If several authed calls race a 401 at once (e.g.
  // Dashboard's Future.wait of 3 calls right as the access token expires),
  // each independently reading and POSTing the refresh token would mean only
  // the first one lands — the rest replay a now-revoked token, get a 401
  // back, and clearSession() wipes out the valid pair the first call just
  // saved. Dedupe so only one refresh actually hits the network per expiry;
  // the rest await its result and retry with the token it obtained.
  Future<bool>? _refreshInFlight;

  /// 401 = the token expired. A 403 "Access denied. Requires one of: …" means the token's
  /// *role* is out of date (e.g. the user was just promoted to creator — backend ADR 132): the
  /// refresh endpoint re-reads the role, so one refresh + retry fixes it too.
  static bool _needsRefresh(http.BaseResponse res) =>
      res.statusCode == 401 ||
      (res.statusCode == 403 && res is http.Response && res.body.contains('Requires one of'));

  /// Store a fresh token pair the backend handed back after a role change
  /// (`data.tokens` on POST /creator/page and /creator/apply — backend ADR 132).
  Future<void> saveTokensFrom(Map<String, dynamic>? data) async {
    final tokens = data?['tokens'];
    if (tokens is! Map) return;
    final access = tokens['accessToken'];
    final refresh = tokens['refreshToken'];
    if (access is String && refresh is String) {
      await _storage.write(key: _kRefresh, value: refresh);
      await _storage.write(key: _kAccess, value: access);
    }
  }

  Future<bool> _tryRefresh() {
    return _refreshInFlight ??=
        _doRefresh().whenComplete(() => _refreshInFlight = null);
  }

  Future<bool> _doRefresh() async {
    final String? rt;
    try {
      rt = await secureRead(_kRefresh).timeout(storageTimeout);
    } catch (_) {
      // The token couldn't be *read* (Keychain locked, slow storage): that says nothing
      // about the session, so keep it and let the next call try again.
      return false;
    }
    if (rt == null) {
      await clearSession();
      _sessionExpired.add(null);
      return false;
    }

    http.Response res;
    try {
      res = await httpClient
          .post(
            _uri('/auth/refresh'),
            headers: _baseHeaders,
            body: jsonEncode({'refreshToken': rt}),
          )
          .timeout(_timeout);
    } catch (_) {
      // The refresh *request itself* failed to complete (timeout/socket
      // error) — we never got a verdict from the backend on whether this
      // refresh token is still valid. Treating that the same as a confirmed
      // 401 (see below) used to wipe the session and force a logout on a
      // plain connectivity blip. Fail this attempt only; the token is left
      // intact so the next authed call can just try again.
      return false;
    }

    if (res.statusCode == 200) {
      final data =
          (jsonDecode(res.body) as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      // Refresh token first: the old one is already spent, so if the app is killed
      // between the two writes, a new refresh token with a stale access token recovers
      // (one more refresh); the reverse would leave only the spent one.
      await _storage.write(key: _kRefresh, value: data['refreshToken'] as String);
      await _storage.write(key: _kAccess, value: data['accessToken'] as String);
      return true;
    }

    // Only a 401/403 is the backend rejecting the refresh token. A 5xx (the server
    // restarting during a deploy, a proxy 502) or a 429 says nothing about the
    // session: keep it, as for a network error above.
    if (res.statusCode != 401 && res.statusCode != 403) return false;

    // The backend was actually reached and rejected the refresh token
    // outright — this is a confirmed-dead session, not a network hiccup.
    await clearSession();
    _sessionExpired.add(null);
    return false;
  }
}

/// A decoded JSON response together with its HTTP status ([ApiClient.send]).
class ApiResponse {
  final int statusCode;
  final Map<String, dynamic> body;

  const ApiResponse(this.statusCode, this.body);

  bool get ok => statusCode >= 200 && statusCode < 300;

  /// The backend's `data` payload.
  dynamic get data => body['data'];

  /// The backend's human-readable message (errors carry one).
  String get message => (body['message'] as String?) ?? 'Request failed ($statusCode)';
}
