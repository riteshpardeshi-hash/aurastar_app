import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/utils/asset_cache_key.dart';

/// Every remote image in the app goes through here (thumbnails, covers, logos,
/// avatars) instead of `Image.network` / `NetworkImage`.
///
/// Why: the backend re-signs every S3 URL on every response, so `Image.network`
/// (keyed by the raw URL, memory only) downloaded the same picture again on every
/// screen visit, every search and every app start, and decoded it at full size even
/// for a 54 px tile. This:
/// - keeps the file on disk, keyed by [assetCacheKey] (the URL without its
///   signature), so a re-signed URL for the same picture is a cache hit;
/// - decodes it at the size it is shown (× the screen's pixel ratio), not full size;
/// - shows [placeholder] while loading and [error] (or the placeholder) on failure.
class AppNetworkImage extends StatelessWidget {
  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Widget? placeholder;
  final Widget? error;
  final Alignment alignment;

  const AppNetworkImage(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.placeholder,
    this.error,
    this.alignment = Alignment.center,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = placeholder ?? const SizedBox.shrink();
    if (url.isEmpty) return SizedBox(width: width, height: height, child: error ?? fallback);
    return LayoutBuilder(builder: (context, constraints) {
      final w = width ?? (constraints.hasBoundedWidth ? constraints.maxWidth : null);
      return CachedNetworkImage(
        imageUrl: url,
        cacheKey: assetCacheKey(url),
        width: width,
        height: height,
        fit: fit,
        alignment: alignment,
        memCacheWidth: decodeWidth(context, w),
        fadeInDuration: const Duration(milliseconds: 120),
        fadeOutDuration: Duration.zero,
        placeholder: (_, __) => fallback,
        errorWidget: (_, __, ___) => error ?? fallback,
      );
    });
  }
}

/// Pixel width to decode an image shown [logicalWidth] wide: the screen's pixel
/// ratio applied, rounded up to a 64 px step so near-identical sizes share one
/// decoded copy in memory. Null (full size) when the width is unknown.
int? decodeWidth(BuildContext context, double? logicalWidth) {
  if (logicalWidth == null || !logicalWidth.isFinite || logicalWidth <= 0) return null;
  final px = logicalWidth * MediaQuery.devicePixelRatioOf(context);
  return ((px / 64).ceil() * 64).clamp(64, 2048);
}

/// The [ImageProvider] twin of [AppNetworkImage], for `CircleAvatar.backgroundImage`
/// and `DecorationImage`: disk-cached under the unsigned key, decoded at [maxWidth]
/// pixels when given.
ImageProvider appImageProvider(String url, {int? maxWidth}) =>
    CachedNetworkImageProvider(url, cacheKey: assetCacheKey(url), maxWidth: maxWidth);
