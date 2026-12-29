import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:mobo_crm/initilisation.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shimmer/shimmer.dart';

import '../../../core/company/session/company_session_manager.dart';
import '../../../services/device_user_agent.dart';

/// Outline variants for [ProfileImage]: a circle, a rounded square or a plain square.
enum ProfileImageShape { circle, rounded, square }

/// A reusable profile avatar widget that loads user image from Odoo server
/// or from provided base64 bytes, with shimmer placeholder, error fallback,
/// and optional tap gesture.
///
/// Features:
///   - Automatic fetch of the logged-in user's `/web/image/res.users/{userId}/image_1920`
///   - Session cookie authentication via `OdooClientManager`
///   - Supports direct base64 image input (`isByte: true`)
///   - Different shapes: circle (default), rounded square, full square
///   - Custom border, shimmer colors, tap callback
///   - Cached via `CachedNetworkImage` with user-specific cache key
///   - Fallback to person icon on error or no image
///
/// Typical use: app bar avatar, user profile header, comment authors, list items.
class ProfileImage extends StatefulWidget {
  /// Width and height of the avatar in logical pixels.
  final double size;

  /// Outline of the avatar: circle, rounded square (radius 12) or square.
  final ProfileImageShape shape;

  /// Optional border drawn around the avatar.
  final BoxBorder? border;

  /// Called when the avatar is tapped; null makes it non-interactive.
  final VoidCallback? onTap;

  /// Base colour of the loading shimmer; defaults to light grey.
  final Color? shimmerBaseColor;

  /// Highlight colour of the loading shimmer; defaults to a lighter grey.
  final Color? shimmerHighlightColor;

  /// Whether to load the image into memory instead of via the network: from [base64Image] if given, otherwise from the logged-in user's `image_1920`.
  final bool isByte;

  /// Base64-encoded image bytes used when [isByte] is true; null or empty shows the placeholder.
  final String? base64Image;

  const ProfileImage({
    super.key,
    this.size = 40,
    this.shape = ProfileImageShape.circle,
    this.border,
    this.onTap,
    this.shimmerBaseColor,
    this.shimmerHighlightColor,
    this.isByte = false,
    this.base64Image,
  });

  @override
  State<ProfileImage> createState() => _ProfileImageState();
}

/// State for [ProfileImage]: holds the decoded image and loading flag for the in-memory modes.
class _ProfileImageState extends State<ProfileImage> {
  /// The decoded image once loaded in byte mode; null until then or on failure.
  MemoryImage? memoryImage;

  /// Whether the in-memory image is still being loaded (shows the shimmer).
  bool loading = false;

  @override
  void initState() {
    super.initState();
    if (widget.isByte && widget.base64Image != null) {
      _loadImageFromBase64();
    } else if (widget.isByte) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadImageFromOdoo();
      });
    }
  }

  /// Decodes [ProfileImage.base64Image] into a [MemoryImage]; a missing or invalid string leaves the placeholder.
  void _loadImageFromBase64() {
    try {
      if (widget.base64Image != null && widget.base64Image!.isNotEmpty) {
        final imageData = base64Decode(widget.base64Image!);
        if (mounted) {
          setState(() {
            memoryImage = MemoryImage(Uint8List.fromList(imageData));
            loading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() => loading = false);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  /// Reads `image_1920` of the logged-in `res.users` record and decodes it; failures are ignored and leave the placeholder.
  Future<void> _loadImageFromOdoo() async {
    if (mounted) {
      setState(() => loading = true);
    }
    try {
      final odooManager =
          Provider.of<OdooClientManager>(context, listen: false);
      final client = odooManager.client;
      final userId = odooManager.currentsession?.userId;

      if (userId == null || client == null) {
        return;
      }

      final result = await CompanySessionManager.callKwWithCompany({
        'model': 'res.users',
        'method': 'search_read',
        'args': [
          [
            ['id', '=', userId]
          ]
        ],
        'kwargs': {
          'fields': ['image_1920'],
        },
      });

      if (result != null && result.isNotEmpty) {
        final imageBase64 = result[0]['image_1920'];
        if (imageBase64 != null && imageBase64 != 'false') {
          final imageData = base64Decode(imageBase64);
          if (mounted) {
            setState(() {
              memoryImage = MemoryImage(Uint8List.fromList(imageData));
              loading = false;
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
    return Consumer<OdooClientManager>(
      builder: (context, odooProvider, child) {
        final hasValidSession = odooProvider.currentsession != null;
        final hasValidUrl =
            odooProvider.url != null && odooProvider.url!.isNotEmpty;
        final hasValidUserId = odooProvider.currentsession?.userId != null;

        String? imageUrl;
        String? sessionId;

        if (hasValidSession && hasValidUrl && hasValidUserId) {
          imageUrl =
              "${odooProvider.url}/web/image/res.users/${odooProvider.currentsession!.userId}/image_1920";
          sessionId = odooProvider.currentsession!.sessionId;
        }

        Widget imageWidget;

        if (widget.isByte) {
          if (loading) {
            imageWidget = _buildShimmer();
          } else if (memoryImage != null) {
            imageWidget = Image(
              image: memoryImage!,
              width: widget.size,
              height: widget.size,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return _buildError();
              },
            );
          } else {
            imageWidget = _buildError();
          }
        } else if (!hasValidSession ||
            !hasValidUrl ||
            !hasValidUserId ||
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
            cacheKey: "profile_image_${odooProvider.currentsession!.userId}",
            maxWidthDiskCache: 200,
            maxHeightDiskCache: 200,
          );
        }

        return widget.onTap != null
            ? GestureDetector(
                onTap: widget.onTap,
                child: _buildShape(child: imageWidget),
              )
            : _buildShape(child: imageWidget);
      },
    );
  }

  /// Clips [child] to the configured [ProfileImage.shape] and draws the border.
  Widget _buildShape({required Widget child}) {
    switch (widget.shape) {
      case ProfileImageShape.rounded:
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
      case ProfileImageShape.square:
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(border: widget.border),
          clipBehavior: Clip.antiAlias,
          child: child,
        );
      case ProfileImageShape.circle:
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
          color: Colors.white,
          shape: widget.shape == ProfileImageShape.circle
              ? BoxShape.circle
              : BoxShape.rectangle,
          borderRadius: widget.shape == ProfileImageShape.rounded
              ? BorderRadius.circular(12)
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
        shape: widget.shape == ProfileImageShape.circle
            ? BoxShape.circle
            : BoxShape.rectangle,
        borderRadius: widget.shape == ProfileImageShape.rounded
            ? BorderRadius.circular(12)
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
