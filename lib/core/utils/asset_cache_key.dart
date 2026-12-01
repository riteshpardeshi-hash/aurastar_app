/// A stable cache key for a presigned S3 / CDN asset URL.
///
/// The backend re-signs `thumbnailUrl` / `videoUrl` on every read — a fresh
/// `?X-Amz-Signature=…&X-Amz-Date=…&X-Amz-Expires=…` on each response — so the
/// *same* stored object arrives as a different URL string every time. Keying
/// an image or file cache on the raw URL therefore misses on every re-sign
/// and re-downloads the asset (the "thumbnails reload on every screen" bug).
///
/// This drops the URL-signing parameters (S3 `X-Amz-*` and `x-id`, CloudFront
/// `Signature` / `Expires` / `Key-Pair-Id` / `Policy`) and the fragment,
/// collapsing every signed variant of one object to a single key. Every other
/// query parameter is kept: a Facebook/Google profile-photo URL identifies the
/// *person* in its query (same path for everyone), and a `?v=` cache-buster
/// must still make a new key. Returns the input unchanged if it doesn't parse
/// as an absolute URL, so a bare key or a data: URI is passed straight through.
String assetCacheKey(String url) {
  if (url.isEmpty) return url;
  final u = Uri.tryParse(url);
  if (u == null || !u.hasScheme || u.authority.isEmpty) return url;
  final kept = u.query.isEmpty
      ? const <String>[]
      : (u.query.split('&').where((p) => p.isNotEmpty && !_isSigningParam(p)).toList()
        ..sort());
  final base = '${u.scheme}://${u.authority}${u.path}';
  return kept.isEmpty ? base : '$base?${kept.join('&')}';
}

const _signingParams = {'x-id', 'signature', 'expires', 'key-pair-id', 'policy', 'awsaccesskeyid'};

bool _isSigningParam(String pair) {
  final name = Uri.decodeQueryComponent(pair.split('=').first).toLowerCase();
  return name.startsWith('x-amz-') || _signingParams.contains(name);
}
