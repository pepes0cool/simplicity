import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class AppNetworkImage extends StatelessWidget {
  final String? imageUrl;
  final Widget fallback;
  final BoxFit fit;
  final double? width;
  final double? height;
  final double? cacheWidth;
  final double? cacheHeight;
  final BorderRadius? borderRadius;
  final AlignmentGeometry alignment;

  const AppNetworkImage({
    super.key,
    required this.imageUrl,
    required this.fallback,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.cacheWidth,
    this.cacheHeight,
    this.borderRadius,
    this.alignment = Alignment.center,
  });

  @override
  Widget build(BuildContext context) {
    final child = _buildImage(context);
    if (borderRadius == null) {
      return child;
    }
    return ClipRRect(borderRadius: borderRadius!, child: child);
  }

  Widget _buildImage(BuildContext context) {
    final url = imageUrl?.trim();
    if (url == null || url.isEmpty) {
      return fallback;
    }

    if (_isAssetPath(url)) {
      return Image.asset(
        url,
        width: width,
        height: height,
        fit: fit,
        alignment: alignment,
        gaplessPlayback: true,
        filterQuality: FilterQuality.low,
        cacheWidth: _resolveCacheDimension(context, cacheWidth ?? width),
        cacheHeight: _resolveCacheDimension(context, cacheHeight ?? height),
        errorBuilder: (context, error, stackTrace) {
          if (kDebugMode) {
            debugPrint('[AppNetworkImage] failed asset=$url error=$error');
          }
          return fallback;
        },
      );
    }

    return Image.network(
      url,
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      gaplessPlayback: true,
      filterQuality: FilterQuality.low,
      cacheWidth: _resolveCacheDimension(context, cacheWidth ?? width),
      cacheHeight: _resolveCacheDimension(context, cacheHeight ?? height),
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return fallback;
      },
      errorBuilder: (context, error, stackTrace) {
        if (kDebugMode) {
          debugPrint('[AppNetworkImage] failed url=$url error=$error');
        }
        return fallback;
      },
    );
  }

  bool _isAssetPath(String value) {
    return value.startsWith('assets/') || value.startsWith('packages/');
  }

  int? _resolveCacheDimension(BuildContext context, double? logicalSize) {
    if (logicalSize == null || !logicalSize.isFinite || logicalSize <= 0) {
      return null;
    }
    return (logicalSize * MediaQuery.devicePixelRatioOf(context)).round();
  }
}
