import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aura_app/features/arcade/services/arcade_progress_service.dart';

// Home's "n / 40 today" stayed at 0 after a game played from a brand page (11 Dec 2026): it
// only reloaded after opening the arcade from Home. Every save now tells listeners.
void main() {
  test('saving arcade progress notifies listeners', () async {
    SharedPreferences.setMockInitialValues({});
    var calls = 0;
    void hit() => calls++;
    ArcadeProgressService.saved.addListener(hit);
    addTearDown(() => ArcadeProgressService.saved.removeListener(hit));
    await ArcadeProgressService.save(const ArcadeProgress().withScore('glow-hunt', 12));
    expect(calls, 1);
  });
}
