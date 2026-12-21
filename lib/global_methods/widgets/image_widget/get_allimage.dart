import 'dart:convert';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:mobo_crm/global_methods/widgets/activity_icon.dart';
import 'package:mobo_crm/initilisation.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

import '../../../core/company/session/company_session_manager.dart';
import '../../../services/device_user_agent.dart';

/// Outline variants for [OdooByteImage]: a circle, a rounded square or a square with a configurable radius.
enum ImageShape { circle, rounded, square }

/// A versatile widget that displays images from Odoo records (via RPC fetch or direct base64).
///
/// Two loading modes:
///   1. **Network mode** (`useNetworkImage: true`): Loads image directly via `/web/image` endpoint
///      using authenticated session cookie. Best for large/frequently changing images.
///   2. **Byte mode** (`useNetworkImage: false`): Fetches `image_XXXX` field via `search_read`,
///      decodes base64 into `MemoryImage`. Ideal for small/static images or offline-first apps.
///
/// Features:
///   - Automatic session check & fetch
///   - Shimmer placeholder during load
///   - Person icon fallback on error/no image
///   - Custom shape (circle, rounded, square) with optional border
///   - Optional tap gesture
///   - Stacked activity icon overlay (when `isStacked: true`)
///   - High-quality caching via `CachedNetworkImage` (network mode)
///
/// Typical use: user avatars, partner logos, product images, lead/opportunity thumbnails.
class OdooByteImage extends StatefulWidget {
  /// Odoo model the image belongs to, e.g. `res.partner`.
  final String model;

  /// Id of the record; a value of zero or less shows the placeholder in network mode.
  final int recordId;

  /// Width and height of the image in logical pixels.
  final double size;

  /// Name of the binary field to load, e.g. `image_128` or `image_1920`.
  final String imageQuality;

  /// Outline of the image: circle, rounded square (radius 12) or square.
  final ImageShape shape;

  /// Optional border drawn around the image.
  final BoxBorder? border;

  /// Called when the image is tapped.
  final VoidCallback? onTap;

  /// Base colour of the loading shimmer; defaults to light grey.
  final Color? shimmerBaseColor;

  /// Highlight colour of the loading shimmer; defaults to a lighter grey.
  final Color? shimmerHighlightColor;

  /// Corner radius used for [ImageShape.square]; defaults to 5.
  final double? squareBorderRadius;

  /// Activity type name for the stacked [ActivityIcon] when [isStacked] is true.
  final String type;

  /// Activity state for the stacked [ActivityIcon] when [isStacked] is true.
  final String state;

  /// Whether to load the image over HTTP with the session cookie (true) or read the field via `search_read` into memory (false).
  final bool useNetworkImage;

  /// Whether to overlay an [ActivityIcon] at the bottom-right corner of the image.
  final bool isStacked;

  const OdooByteImage(
      {super.key,
      this.state = '',
      this.type = '',
      this.imageQuality = 'image_1920',
      required this.model,
      required this.recordId,
      this.size = 40,
      this.shape = ImageShape.circle,
      this.border,
      this.onTap,
      this.shimmerBaseColor,
      this.shimmerHighlightColor,
      this.squareBorderRadius,
      this.useNetworkImage = false,
      this.isStacked = false
      });

  @override
  State<OdooByteImage> createState() => _OdooByteImageState();
}

/// State for [OdooByteImage]: holds the in-memory image and loading flag for byte mode.
class _OdooByteImageState extends State<OdooByteImage> {
  /// The decoded image once loaded in byte mode; null until then or on failure.
  MemoryImage? memoryImage;

  /// Whether the byte-mode fetch is running (shows the shimmer).
  bool loading = false;

  /// Unused; never assigned.
  int? userId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async{
      await context.read<OdooClientManager>().ensureSession();
      if (!widget.useNetworkImage) {
        _loadImage();
      }
    });
  }

  /// Reads [OdooByteImage.imageQuality] of the record with `search_read` and decodes it; failures are ignored and leave the placeholder.
  Future<void> _loadImage() async {
    if (mounted) {
      setState(() => loading = true);
    }
    try {

      final result = await CompanySessionManager.callKwWithCompany({
        'model': widget.model,
        'method': 'search_read',
        'args': [
          [
            ['id', '=', widget.recordId]
          ]
        ],
        'kwargs': {
          'fields': [widget.imageQuality],
          'limit': 1,
        },
      });

      if (result != null && result.isNotEmpty) {
        final imageBase64 = result[0][widget.imageQuality];
        if (imageBase64 != null && imageBase64 != 'false') {
          final imageData = base64Decode(imageBase64);
          if (mounted) {
            setState(() {
              memoryImage = MemoryImage(Uint8List.fromList(imageData));
            });
          }
        }
      }
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget imageWidget;

    if (widget.useNetworkImage) {
      final odooManager =
          Provider.of<OdooClientManager>(context, listen: false);

      final hasValidSession = odooManager.currentsession != null;
      final hasValidUrl =
          odooManager.url != null && odooManager.url!.isNotEmpty;
      final hasValidRecordId = widget.recordId > 0;

      String? imageUrl;
      String? sessionId;

      if (hasValidSession && hasValidUrl && hasValidRecordId) {
        imageUrl =
            "${odooManager.url}/web/image/${widget.model}/${widget.recordId}/${widget.imageQuality}";
        sessionId = odooManager.currentsession!.sessionId;
      }

      if (!hasValidSession ||
          !hasValidUrl ||
          !hasValidRecordId ||
          imageUrl == null) {
        imageWidget = _buildError();
      } else {
        imageWidget = CachedNetworkImage(
          imageUrl: imageUrl,
          httpHeaders: {
            ...CompanySessionManager.skipSessionRotationHeader,
            "Cookie": "session_id=$sessionId",
            "User-Agent": DeviceUserAgent.value,
          },
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
          placeholder: (context, url) => _buildShimmer(),
          errorWidget: (context, url, error) {
            return _buildError();
          },
          cacheKey:
              "odoo_image_${widget.model}_${widget.recordId}_${widget.imageQuality}",
          maxWidthDiskCache: 200,
          maxHeightDiskCache: 200,
        );
      }
    } else {
      if (loading) {
        imageWidget = _buildShimmer();
      } else if (memoryImage != null) {
        imageWidget = Image(
          image: memoryImage!,
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => _buildError(),
        );
      } else {
        imageWidget = _buildError();
      }
    }

    return GestureDetector(
      onTap: widget.onTap,
      child: widget.isStacked
          ? Stack(
              clipBehavior: Clip.none,
              children: [
                _buildShape(child: imageWidget),
                Positioned(
                  bottom: -10,
                  right: -15,
                  child: ActivityIcon(
                    filled: true,
                    radius: 14,
                    size: 15,
                    activityType: widget.type,
                    activityState: widget.state,
                  ),
                ),
              ],
            )
          : _buildShape(child: imageWidget),
    );
  }

  /// Clips [child] to the configured [OdooByteImage.shape] and draws the border.
  Widget _buildShape({required Widget child}) {
    switch (widget.shape) {
      case ImageShape.rounded:
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            border: widget.border,
            borderRadius: BorderRadius.circular(12),
          ),
          clipBehavior: Clip.antiAlias,
          child: child,
        );
      case ImageShape.square:
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            border: widget.border,
            borderRadius: BorderRadius.circular(widget.squareBorderRadius ?? 5),
          ),
          clipBehavior: Clip.antiAlias,
          child: child,
        );
      case ImageShape.circle:
        return ClipOval(
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(border: widget.border),
            child: child,
          ),
        );
    }
  }

  /// Builds the shimmer placeholder shown while the image loads.
  Widget _buildShimmer() {
    return Shimmer.fromColors(
      baseColor: widget.shimmerBaseColor ?? Colors.grey[300]!,
      highlightColor: widget.shimmerHighlightColor ?? Colors.grey[100]!,
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: Colors.grey[300]!,
          shape: widget.shape == ImageShape.circle
              ? BoxShape.circle
              : BoxShape.rectangle,
          borderRadius: widget.shape == ImageShape.rounded
              ? BorderRadius.circular(12)
              : widget.shape == ImageShape.square
                  ? BorderRadius.circular(widget.squareBorderRadius ?? 5)
                  : null,
        ),
      ),
    );
  }

  /// Builds the grey person-icon fallback for a failed or missing image.
  Widget _buildError() {
    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: Colors.grey[300],
        shape: widget.shape == ImageShape.circle
            ? BoxShape.circle
            : BoxShape.rectangle,
        borderRadius: widget.shape == ImageShape.rounded
            ? BorderRadius.circular(12)
            : widget.shape == ImageShape.square
                ? BorderRadius.circular(widget.squareBorderRadius ?? 5)
                : null,
      ),
      child: Icon(
        Icons.person,
        size: widget.size * 0.6,
        color: Colors.grey[600],
      ),
    );
  }
}

/// Simple widget to display a base64-encoded image with fallback UI.
///
/// Features:
///   - Decodes base64 string to memory image
///   - Rounded clipping with configurable radius
///   - Grey placeholder + broken image icon on error/missing data
///
/// Useful for static images stored in Odoo fields or local cache.
class Base64ImageView extends StatelessWidget {
  /// Base64-encoded image; null, empty or the string `false` (Odoo's empty value) shows a grey image icon.
  final String? base64String;

  /// Width and height of the image in logical pixels.
  final double size;

  /// Corner radius of the clipped image and the placeholders.
  final double borderRadius;

  const Base64ImageView({
    super.key,
    required this.base64String,
    this.size = 100,
    this.borderRadius = 8,
  });

  @override
  Widget build(BuildContext context) {
    if (base64String == null ||
        base64String!.isEmpty ||
        base64String == 'false') {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.grey.shade200,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
        child: const Icon(Icons.image, color: Colors.grey),
      );
    }

    try {
      Uint8List imageBytes = base64Decode(base64String!);
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.memory(
          imageBytes,
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      );
    } catch (e) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.grey.shade200,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
        child: const Icon(Icons.broken_image, color: Colors.grey),
      );
    }
  }
}
