/// Returns null if [uri] is a recognized deep link shape `_handleLink` in
/// main.dart knows how to route (`/challenge/{id}`, `/brand/{id}`, `/ref/{code}` or `/s/{code}`).
/// Otherwise returns a short reason, used to show the user a visible error
/// instead of `_handleLink` silently doing nothing.
String? deepLinkValidationError(Uri uri) {
  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  // Founding Creator page (ADR 182): `/founders` or `/founders/CODE`.
  if (segments.isNotEmpty && segments[0] == 'founders') return null;
  if (segments.length < 2) return 'unrecognized link';
  if (segments[0] == 'challenge') {
    return segments[1].isEmpty ? 'missing challenge id' : null;
  }
  if (segments[0] == 'brand') {
    return segments[1].trim().isEmpty ? 'missing brand id' : null;
  }
  // Squad invites (ADR 049): `/s/CODE`.
  if (segments[0] == 's') {
    return segments[1].trim().isEmpty ? 'missing squad code' : null;
  }
  if (segments[0] == 'ref') {
    return segments[1].trim().isEmpty ? 'missing referral code' : null;
  }
  return 'unrecognized link';
}
