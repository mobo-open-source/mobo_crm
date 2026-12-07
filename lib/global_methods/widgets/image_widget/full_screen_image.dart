import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Full-screen image viewer with pinch-to-zoom, double-tap zoom, and Hero animation support.
///
/// Supports two input modes:
///   1. Raster image via `ImageProvider` (network, asset, memory, file)
///   2. SVG via raw string content (`svgString`)
///
/// Features:
///   - Interactive zoom (min 0.5× → max 4×)
///   - Double-tap to zoom in/out (centered on tap position)
///   - Optional Hero tag for smooth transition animation from list/grid
///   - Dark/light theme aware background
///   - Simple app bar with back button
///   - Tap anywhere outside image to close
///
/// Usage examples:
/// ```dart
/// // From network image
/// Navigator.push(
///   context,
///   MaterialPageRoute(
///     builder: (_) => FullScreenImage(
///       imageProvider: CachedNetworkImageProvider(url),
///       tag: 'profile_$userId',
///     ),
///   ),
/// );
///
/// // From SVG string
/// FullScreenImage.svg(svgString: rawSvgContent);
/// ```
class FullScreenImage extends StatefulWidget {
  /// Raster image to display; null in the [FullScreenImage.svg] constructor.
  final ImageProvider? imageProvider;

  /// Raw SVG markup to display; null for raster images.
  final String? svgString;

  /// Hero tag shared with the thumbnail for the open/close transition; null disables the Hero.
  final String? tag;

  const FullScreenImage({
    super.key,
    required this.imageProvider,
    this.tag,
  })  : svgString = null;

  const FullScreenImage.svg({
    super.key,
    required this.svgString,
    this.tag,
  })  : imageProvider = null;

  @override
  State<FullScreenImage> createState() => _FullScreenImageState();
}

/// State for [FullScreenImage]: owns the zoom controller and the last double-tap position.
class _FullScreenImageState extends State<FullScreenImage>
    with SingleTickerProviderStateMixin {
  /// Controller of the interactive viewer; reset or scaled by the double-tap handler.
  late TransformationController _transformationController;

  /// Position of the latest double-tap-down, used to centre the zoom.
  TapDownDetails? _doubleTapDetails;

  @override
  void initState() {
    super.initState();
    _transformationController = TransformationController();
  }

  @override
  void dispose() {
    _transformationController.dispose();
    super.dispose();
  }

  /// Handles a double tap: resets the zoom when already zoomed, otherwise zooms in 3x around the tap position.
  void _handleDoubleTap() {
    if (_transformationController.value != Matrix4.identity()) {
      _transformationController.value = Matrix4.identity();
    } else {
      if (_doubleTapDetails != null) {
        final position = _doubleTapDetails!.localPosition;
        _transformationController.value = Matrix4.identity()
          ..translateByDouble(-position.dx * 2, -position.dy * 2, 0, 1)
          ..scaleByDouble(3.0, 3.0, 3.0, 1);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenSize = MediaQuery.of(context).size;

    Widget child;
    if (widget.imageProvider != null) {
      child = Image(
        image: widget.imageProvider!,
        fit: BoxFit.contain,
        width: screenSize.width,
        height: screenSize.height,
      );
    } else if (widget.svgString != null) {
      child = SvgPicture.string(
        widget.svgString!,
        fit: BoxFit.contain,
        width: screenSize.width,
        height: screenSize.height,
      );
    } else {
      child = const SizedBox();
    }

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF181A20) : Colors.grey[50],
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF181A20) : Colors.grey[50],
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new,
              color: isDark ? Colors.white : Colors.black),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: GestureDetector(
        onTap: () => Navigator.of(context).pop(),
        child: Center(
          child: GestureDetector(
            onDoubleTapDown: (details) => _doubleTapDetails = details,
            onDoubleTap: _handleDoubleTap,
            child: InteractiveViewer(
              transformationController: _transformationController,
              minScale: 0.5,
              maxScale: 4.0,
              child: widget.tag != null
                  ? Hero(tag: widget.tag!, child: child)
                  : child,
            ),
          ),
        ),
      ),
    );
  }
}
