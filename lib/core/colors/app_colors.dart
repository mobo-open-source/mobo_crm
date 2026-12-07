import 'package:flutter/material.dart';

/// Centralized color palette for the entire application.
///
/// All colors used in the UI should be defined/referenced from here
/// to ensure consistency, easy theming, and maintainability.
///
/// Naming conventions used:
/// - Semantic names (success, error, primary, textPrimary...) preferred
/// - Raw/material names (infoIcon, warningBackgroundDark...) for very specific use-cases
/// - Dark/light variants only when needed for specific backgrounds
class AppColors {
  AppColors._();

  /// Brand color (`#C03355`) used for the app bar, primary buttons, links and selected states.
  static const Color primary = Color(0xFFC03355);
  /// White used as the contrast color on brand surfaces.
  static const Color secondaryColor = Color(0xFFffffff);

  /// Near-black (`#101010`) used for primary text in light mode.
  static const Color dark = Color(0xFF101010);
  /// Pure white surface color.
  static const Color white = Color(0xFFFFFFFF);
  /// Light grey (`#F3F3F3`) for generic backgrounds.
  static const Color lightGrey = Color(0xFFF3F3F3);
  /// Off-white (`#FAFAFA`) scaffold background in the light theme; the name keeps its original spelling.
  static const Color scafoldbackground = Color(0xFFFAFAFA);

  /// Generic light background; alias of [lightGrey].
  static const Color background = lightGrey;
  /// Default surface color for cards and sheets; alias of [white].
  static const Color surface = white;
  /// Dark surface color; alias of [dark].
  static const Color surfaceDark = dark;

  /// Primary text color; alias of [dark].
  static const Color textPrimary = dark;
  /// Grey (`#666666`) for secondary and meta text.
  static const Color textSecondary = Color(0xFF666666);
  /// Text and icon color on a [primary] fill; alias of [white].
  static const Color textOnPrimary = white;

  /// Pastel blue for icons on an info background.
  static const Color infoIcon = Color(0xFF90CAF9);
  /// Translucent blue behind an info icon.
  static const Color infoIconBackground = Color(0x332196F3);
  /// Dark-theme background for info banners.
  static const Color infoBackgroundDark = Color(0xFF2D3748);
  /// Lighter variant of the dark-theme info background.
  static const Color infoBackgroundLight = Color(0xFF4A5568);

  /// Pastel green for icons on a success background.
  static const Color successIcon = Color(0xFF81C784);
  /// Translucent green behind a success icon.
  static const Color successIconBackground = Color(0x334CAF50);
  /// Dark-theme background for success banners.
  static const Color successBackgroundDark = Color(0xFF2D4A3D);
  /// Lighter variant of the dark-theme success background.
  static const Color successBackgroundLight = Color(0xFF4A6B5A);

  /// Pastel orange for icons on a warning background.
  static const Color warningIcon = Color(0xFFFFB74D);
  /// Translucent orange behind a warning icon.
  static const Color warningIconBackground = Color(0x33FF9800);
  /// Dark-theme background for warning banners.
  static const Color warningBackgroundDark = Color(0xFF4A3D2D);
  /// Lighter variant of the dark-theme warning background.
  static const Color warningBackgroundLight = Color(0xFF6B5A4A);

  /// Pastel red for icons on an error background.
  static const Color errorIcon = Color(0xFFE57373);
  /// Translucent red behind an error icon.
  static const Color errorIconBackground = Color(0x33F44336);
  /// Dark-theme background for error banners.
  static const Color errorBackgroundDark = Color(0xFF4A2D2D);
  /// Lighter variant of the dark-theme error background.
  static const Color errorBackgroundLight = Color(0xFF6B4A4A);

  /// Green used for success states and positive feedback.
  static const Color success = Color(0xFF4CAF50);
  /// Orange used for warnings.
  static const Color warning = Color(0xFFFF9800);
  /// Red used for errors and destructive actions.
  static const Color error = Color(0xFFF44336);
  /// Blue used for informational states.
  static const Color info = Color(0xFF2196F3);

  /// Fully transparent color.
  static const Color transparent = Colors.transparent;
  /// Color of hairline dividers.
  static const Color divider = Color(0xFFE0E0E0);
  /// Reference shadow color: black at about 10% opacity.
  static const Color shadow = Color(0x1A000000);
}
