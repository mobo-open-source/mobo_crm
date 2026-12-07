import 'package:flutter/material.dart';
import 'package:mobo_crm/utils/globals.dart';

/// A customizable, elevated button with optional loading state.
///
/// Features:
///   - Filled with the app's primary colour; `isBorder: true` only changes the label colour
///   - Built-in loading indicator (circular spinner) when `isLoading: true`
///   - Flat (no elevation) with a 12px corner radius
///   - Disabled state when loading
///
/// Usage:
/// ```dart
/// CustomButton(
///   text: 'Save Changes',
///   onPressed: _save,
///   isLoading: _isSaving,
///   isBorder: true,
///   fontSize: 15,
/// )
/// ```
class CustomButton extends StatelessWidget {
  /// Label shown on the button.
  final String text;

  /// Called on tap; the button is disabled while [isLoading] is true.
  final VoidCallback onPressed;

  /// Accepted for API compatibility; the button always uses the app's primary colour.
  final Color backgroundColor;

  /// Label font size.
  final double fontSize;

  /// Accepted for API compatibility; the corner radius is fixed at 12.
  final double borderRadius;

  /// Accepted for API compatibility; the button height comes from its parent.
  final double height;

  /// Accepted for API compatibility; the fill is always drawn.
  final bool isBackground;

  /// Switches the label colour to the theme's primary colour (outlined style).
  final bool isBorder;

  /// Replaces the label with a spinner and disables the button.
  final bool isLoading;

  const CustomButton({
    super.key,
    this.isBackground = true,
    this.isBorder = false,
    required this.text,
    required this.onPressed,
    this.backgroundColor = Colors.blueAccent,
    this.fontSize = 16,
    this.borderRadius = 4.0,
    this.height = 48,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        elevation: 0,
        padding: const EdgeInsets.symmetric(vertical: 12),
        backgroundColor: AppStyle.primaryColor,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      onPressed: isLoading ? null : onPressed,
      child: isLoading
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2,
              ),
            )
          : Text(
              text,
              style: TextStyle(
                color: isBorder ? Theme.of(context).primaryColor : Colors.white,
                fontSize: fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
    );
  }
}

/// Compact, rounded action chip/button with icon and label.
///
/// Features:
///   - Minimal padding and rounded shape
///   - Customizable background, icon, and text colors
///   - InkWell splash/highlight effect on tap
///   - Ideal for filters, tags, quick actions, or secondary CTAs
///
/// Usage:
/// ```dart
/// ActionChipButton(
///   label: 'Add Tag',
///   icon: Icons.add_circle_outline,
///   onTap: _addTag,
///   backgroundColor: Colors.blue.shade50,
///   iconColor: Colors.blue,
/// )
/// ```
class ActionChipButton extends StatelessWidget {
  /// Text shown inside the chip.
  final String label;

  /// Icon drawn after the label.
  final IconData icon;

  /// Called when the chip is tapped.
  final VoidCallback onTap;

  /// Chip fill; defaults to light grey.
  final Color? backgroundColor;

  /// Icon colour; defaults to `black54`.
  final Color? iconColor;

  /// Label colour; defaults to `black87`.
  final Color? textColor;

  const ActionChipButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.backgroundColor,
    this.iconColor,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? Colors.grey.shade200;
    final iconClr = iconColor ?? Colors.black54;
    final txtClr = textColor ?? Colors.black87;

    return InkWell(
      splashColor: Colors.black.withValues(alpha: 0.4),
      highlightColor: Colors.black.withValues(alpha: 0.4),
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: txtClr,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              icon,
              size: 18,
              color: iconClr,
            ),
          ],
        ),
      ),
    );
  }
}
