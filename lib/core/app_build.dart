/// This app's build number: the number after the `+` in pubspec.yaml's `version:`. The boot
/// screen compares it with Firestore `appConfig/version` to say an update is out. A test keeps
/// it equal to pubspec.yaml, so bumping one without the other fails CI (it once sat at 12 while
/// the store had build 16, so "update available" could not be trusted).
const kAppBuildNumber = 16;

enum AppVersionStatus { ok, softUpdate, forceUpdate }

/// Whether [build] must update (below [minBuild]), should update (below [recommendedBuild])
/// or is fine.
AppVersionStatus appVersionStatus(int build, {required int minBuild, required int recommendedBuild}) {
  if (build < minBuild) return AppVersionStatus.forceUpdate;
  if (build < recommendedBuild) return AppVersionStatus.softUpdate;
  return AppVersionStatus.ok;
}

/// The "What's new" notes to show once after an update (client, 18 Dec 2026: "a notification
/// when the app is updated, when I open the app"): only when this build is newer than the last
/// one opened on this phone, and the notes were written for this build. A fresh install
/// ([lastSeenBuild] null) sees nothing: there is no "new" for someone who has just arrived.
List<String> whatsNewToShow({
  required int build,
  required int? lastSeenBuild,
  required int? notesBuild,
  required List<String> notes,
}) {
  if (lastSeenBuild == null || build <= lastSeenBuild) return const [];
  if (notesBuild != build) return const [];
  return [for (final n in notes) if (n.trim().isNotEmpty) n.trim()];
}
