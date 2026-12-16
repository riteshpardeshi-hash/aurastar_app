import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aura_app/core/services/founders_link.dart';
import 'package:aura_app/core/utils/deep_link_validation.dart';

// Founding Creator links (backend ADR 182): /founders and /founders/CODE, and the Play install
// referrer a fresh Android install carries. Codes are made up.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('reads the invite code from /founders/CODE and accepts /founders on its own', () {
    final base = Uri.parse('https://aura-app-efae1.web.app');
    expect(FoundersLink.codeFrom(base.resolve('/founders/aura42')), 'AURA42');
    expect(FoundersLink.codeFrom(base.resolve('/founders')), isNull);
    expect(FoundersLink.codeFrom(base.resolve('/founders/bad!code')), isNull);
    expect(FoundersLink.isFoundersLink(base.resolve('/founders/')), isTrue);
    expect(FoundersLink.isFoundersLink(base.resolve('/ref/AURA42')), isFalse);
    expect(deepLinkValidationError(base.resolve('/founders')), isNull);
    expect(deepLinkValidationError(base.resolve('/founders/AURA42')), isNull);
    expect(deepLinkValidationError(base.resolve('/nope')), 'unrecognized link');
  });

  test('remembers the source and the code for sign-up', () async {
    await FoundersLink.remember(code: 'AURA42');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(FoundersLink.pendingSourceKey), 'founders_link');
    expect(prefs.getString(FoundersLink.pendingCodeKey), 'AURA42');
    await FoundersLink.clearPendingSource();
    expect(await FoundersLink.pendingSource(), isNull);
  });

  test('parses the install referrer, ignoring other sources and bad codes', () {
    expect(FoundersLink.parseReferrer('utm_source=founders_link&code=aura42'), (source: 'founders_link', code: 'AURA42'));
    expect(FoundersLink.parseReferrer('utm_source=founders_link'), (source: 'founders_link', code: null));
    expect(FoundersLink.parseReferrer('utm_source=google-play&utm_medium=organic'), (source: null, code: null));
    expect(FoundersLink.parseReferrer('utm_source=founders_link&code=x!'), (source: 'founders_link', code: null));
    expect(FoundersLink.parseReferrer(null), (source: null, code: null));
  });

  test('reads the install referrer once, and a code from a link wins over it', () async {
    SharedPreferences.setMockInitialValues({FoundersLink.pendingCodeKey: 'LINK01'});
    var calls = 0;
    Future<String?> read() async {
      calls++;
      return 'utm_source=founders_link&code=PLAY99';
    }

    await FoundersLink.readInstallReferrerOnce(read: read);
    await FoundersLink.readInstallReferrerOnce(read: read);
    final prefs = await SharedPreferences.getInstance();
    expect(calls, 1);
    expect(prefs.getString(FoundersLink.pendingCodeKey), 'LINK01');
    expect(prefs.getString(FoundersLink.pendingSourceKey), 'founders_link');
  });

  test('an install from anywhere else leaves nothing behind', () async {
    await FoundersLink.readInstallReferrerOnce(read: () async => 'utm_source=google-play');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(FoundersLink.pendingSourceKey), isNull);
    expect(prefs.getString(FoundersLink.pendingCodeKey), isNull);
  });
}
