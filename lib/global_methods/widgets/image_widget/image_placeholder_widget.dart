import 'package:flutter/material.dart';

/// A sized placeholder shown while an image loads or when none is available.
class ImagePlaceholder extends StatelessWidget {
  /// Width and height of the placeholder; when set, [width] and [height] are ignored.
  final double? size;

  /// Width of the placeholder when [size] is not given.
  final double? width;

  /// Height of the placeholder when [size] is not given.
  final double? height;

  /// Icon drawn in the centre; null shows only [text].
  final IconData? icon;

  /// Size of the icon in logical pixels.
  final double iconSize;

  /// Colour of the icon; defaults to the theme's primary colour at 60%.
  final Color? iconColor;

  /// Fill colour of the placeholder.
  final Color backgroundColor;

  /// Text shown instead of, or under, the icon.
  final String? text;

  /// Style of [text]; defaults to the theme's body text.
  final TextStyle? textStyle;

  /// Corner radius for the rectangle shape; defaults to 8 (100 for a circle).
  final BorderRadius? borderRadius;

  /// Whether the placeholder is a rectangle or a circle.
  final BoxShape shape;

  /// Optional border around the placeholder.
  final BoxBorder? border;

  /// Gap between the icon and the text when both are shown.
  final double spacing;

  /// Widget shown in place of the icon and text.
  final Widget? customWidget;

  /// Shadow strength; zero draws no shadow.
  final double elevation;

  /// Colour of the shadow.
  final Color shadowColor;

  const ImagePlaceholder({
    super.key,
    this.size,
    this.width,
    this.height,
    this.icon = Icons.image,
    this.iconSize = 40,
    this.iconColor,
    this.backgroundColor = const Color(0xFFEEEEEE),
    this.text,
    this.textStyle,
    this.borderRadius,
    this.shape = BoxShape.rectangle,
    this.border,
    this.spacing = 8.0,
    this.customWidget,
    this.elevation = 0,
    this.shadowColor = Colors.black,
  }) : assert(
          (size != null) || (width != null && height != null),
          'Either size or both width and height must be provided',
        );

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color defaultIconColor =
        theme.colorScheme.primary.withValues( alpha: 0.6);
    final TextStyle defaultTextStyle =
        theme.textTheme.bodyMedium ?? const TextStyle();

    final double containerWidth = size ?? width!;
    final double containerHeight = size ?? height!;

    final BorderRadius effectiveBorderRadius = borderRadius ??
        (shape == BoxShape.circle
            ? BorderRadius.circular(100)
            : BorderRadius.circular(8));

    return Container(
      width: containerWidth,
      height: containerHeight,
      decoration: BoxDecoration(
        color: backgroundColor,
        shape: shape,
        borderRadius:
            shape == BoxShape.rectangle ? effectiveBorderRadius : null,
        border: border,
        boxShadow: elevation > 0
            ? [
                BoxShadow(
                  color: shadowColor.withValues(   alpha: 0.3),
                  blurRadius: elevation * 2,
                  spreadRadius: elevation / 2,
                  offset: Offset(0, elevation / 2),
                )
              ]
            : null,
      ),
      child: customWidget ??
          Center(
            child: text == null
                ? Icon(
                    icon,
                    size: iconSize,
                    color: iconColor ?? defaultIconColor,
                  )
                : icon == null
                    ? Text(
                        text!,
                        style: textStyle ?? defaultTextStyle,
                        textAlign: TextAlign.center,
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            icon,
                            size: iconSize,
                            color: iconColor ?? defaultIconColor,
                          ),
                          SizedBox(height: spacing),
                          Text(
                            text!,
                            style: textStyle ?? defaultTextStyle,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
          ),
    );
  }
}
