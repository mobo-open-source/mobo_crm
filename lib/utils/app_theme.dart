import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Extension to adjust color brightness using HSL color space.
///
/// Allows increasing or decreasing lightness of a color safely
/// while keeping hue and saturation unchanged.
extension ColorBrightness on Color {
  /// Returns a new color with adjusted brightness.
  ///
  /// [brightnessDelta] → Positive = lighter, Negative = darker
  /// Value is clamped between 0.0 and 1.0.
  Color withBrightness(double brightnessDelta) {
    final hsl = HSLColor.fromColor(this);

    final newLightness = (hsl.lightness + brightnessDelta).clamp(0.0, 1.0);
    return hsl.withLightness(newLightness).toColor();
  }
}

/// Centralized application theme configuration.
///
/// Contains:
/// • Primary & secondary brand colors
/// • Light theme configuration
/// • Dark theme configuration
/// • Common component theming (AppBar, Buttons, Inputs)
class AppTheme {

  /// Main brand color used across the app.
  static const Color primaryColor = Color(0xFFC03355);

  /// Secondary supporting color (usually backgrounds / contrast).
  static const Color secondaryColor = Color(0xFFffffff);

  /// Primary text colour in light mode (`#101010`).
  static const Color dark = Color(0xFF101010);
  /// Pure white, used for light-mode surfaces and for text and icons on Mobo-coloured fills.
  static const Color white = Color(0xFFFFFFFF);
  /// Fill of text fields and dropdowns in light mode (`#F2F4F6`).
  static const Color inputFillLight = Color(0xFFF2F4F6);
  /// Fill of text fields and dropdowns in dark mode (`grey[850]`, the same as the card colour).
  static final Color inputFillDark = Colors.grey[850]!;
  /// Fill of the search box inside dropdown popups in light mode (`#F3F4F6`).
  static const Color popupSearchFillLight = Color(0xFFF3F4F6);
  /// Pale pink tint (`#FCE7EE`) used as the fill of tag chips and multi-select value chips in light mode.
  static const Color primaryTint = Color(0xFFFCE7EE);

  /// Card and sheet surface colour: white in light mode, `grey[850]` in dark mode.
  static Color surface(bool isDark) => isDark ? Colors.grey[850]! : white;
  /// Returns the form-field fill colour for the current theme.
  static Color inputFill(bool isDark) =>
      isDark ? inputFillDark : inputFillLight;
  /// Returns the hairline border colour of a flat card for the current theme.
  static Color cardBorder(bool isDark) =>
      isDark ? Colors.grey[850]! : Colors.grey[200]!;
  /// Returns the colour of secondary labels such as a due-date caption (`grey[600]` light, `grey[400]` dark).
  static Color secondaryLabelColor(bool isDark) =>
      isDark ? Colors.grey[400]! : Colors.grey[600]!;
  /// Returns the placeholder text colour for the current theme.
  static Color hintColor(bool isDark) =>
      isDark ? Colors.grey[400]! : Colors.grey[600]!;
  /// Returns the colour of entered field values and card body text for the current theme.
  static Color valueColor(bool isDark) => isDark ? Colors.white : dark;
  /// Returns the colour of icons inside form fields for the current theme.
  static Color fieldIconColor(bool isDark) =>
      isDark ? Colors.white : Colors.grey[700]!;

  /// Scaffold background in the light theme (`#FAFAFA`).
  static const Color scaffoldBackground = Color(0xFFFAFAFA);
  /// Scaffold background in the dark theme (`#181A20`).
  static const Color darkScaffold = Color(0xFF181A20);

  /// Card, sheet and dialog surface in dark mode.
  static const Color darkSurface = Color(0xFF1E1E1E);

  /// Light Mobo wash (primary at 8%) behind the filter-sheet option chips and
  /// date fields in light mode.
  static const Color primaryWash = Color(0x14C03355);

  /// A filter option at rest in dark mode: a neutral grey box with a grey
  /// outline. Opaque on purpose, since the translucent wash glows pink on a
  /// dark sheet.
  static final Color darkOptionFill = Colors.grey[700]!;
  /// Outline of a filter option at rest in dark mode; pairs with [darkOptionFill].
  static final Color darkOptionBorder = Colors.grey[600]!;

  /// A selected value in dark mode (tag chips), as mobo Events: a deep Mobo
  /// box (≈ #4F242E) with a 60% Mobo outline, and Mobo text lightened to
  /// stay readable on it (≈ #D66681). The pale [primaryTint] chip glares on
  /// a dark form.
  static final Color darkActiveFill = Color.alphaBlend(
    primaryColor.withValues(alpha: 0.3),
    darkSurface,
  );
  /// Outline of a selected chip in dark mode: the brand colour at 60% opacity.
  static final Color darkActiveBorder = primaryColor.withValues(alpha: 0.6);
  /// Text and icon colour on a selected chip in dark mode: the brand colour lightened to stay readable on [darkActiveFill].
  static final Color darkActiveText =
      HSLColor.fromColor(primaryColor).withLightness(0.62).toColor();

  /// A tag chip's capsule: [primaryTint] with a 35% Mobo outline in light
  /// mode, the [darkActiveFill] box in dark. Radius 20 unless [radius] says.
  static BoxDecoration tagDecoration(bool isDark, {double radius = 20}) =>
      BoxDecoration(
        color: isDark ? darkActiveFill : primaryTint,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: isDark
              ? darkActiveBorder
              : primaryColor.withValues(alpha: 0.35),
          width: 1,
        ),
      );

  /// Text and close-icon colour on a [tagDecoration] chip.
  static Color tagForeground(bool isDark) =>
      isDark ? darkActiveText : primaryColor;

  /// Fill of an inactive submit button in light mode (a form with nothing to
  /// save yet, or a required field still empty). Dark mode keeps `grey[700]`.
  static const Color disabledButtonFill = Color(0xFFBDBDBD);

  /// Label and icon colour of an inactive submit button, in both themes.
  static const Color disabledButtonText = Color(0xFFFFFFFF);

  /// Inactive submit-button fill for the current theme.
  static Color disabledButtonFillFor(bool isDark) =>
      isDark ? Colors.grey[700]! : disabledButtonFill;

  /// Outline of a form field at rest. Light mode needs none, as the grey fill
  /// stands out on the white card, but in dark mode the field fill is the
  /// card's own colour, so without one the field vanishes.
  static Color restingBorderColor(bool isDark) =>
      isDark ? Colors.grey[700]! : Colors.transparent;

  /// Returns the border side of a form field at rest: a [restingBorderColor] outline in dark mode, none in light mode.
  static BorderSide restingBorderSide(bool isDark) =>
      isDark ? BorderSide(color: restingBorderColor(isDark)) : BorderSide.none;

  /// The canonical flat card (§8): white (`grey[850]` in dark mode), radius
  /// 12, a hairline border and the standard card shadow.
  static BoxDecoration flatCardDecoration(bool isDark) => BoxDecoration(
        color: surface(isDark),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: cardBorder(isDark), width: 0.5),
        boxShadow: AppShadows.card,
      );

  /// Checkbox with a Mobo outline that fills Mobo with a white tick when
  /// ticked, in both themes, rather than Material's near-black outline.
  static final CheckboxThemeData checkboxTheme = CheckboxThemeData(
    fillColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected)
          ? primaryColor
          : Colors.transparent,
    ),
    checkColor: WidgetStateProperty.all(white),
    side: WidgetStateBorderSide.resolveWith(
      (states) => const BorderSide(color: primaryColor, width: 2),
    ),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.xs),
    ),
  );

  /// Bare `Card`s get the §8 card fill instead of Material 3's tinted surface.
  static CardThemeData _cardTheme(Color background) =>
      CardThemeData(color: background, surfaceTintColor: Colors.transparent);

  /// Hint and value share one size so a field doesn't appear to resize once
  /// it's filled in; only the weight changes (w400 → w600).
  static TextStyle fieldValueStyle(bool isDark) => TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: isDark ? Colors.white : dark,
      );

  /// Returns the style of hint text in form fields; same size as the value so the field does not resize when filled.
  static TextStyle fieldHintStyle(bool isDark) => TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        color: isDark ? Colors.white54 : Colors.grey[600],
      );

  /// The grey label that sits above a field.
  static TextStyle fieldLabelStyle(bool isDark) => TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: isDark ? Colors.white70 : const Color(0xFF7F7F7F),
      );

  /// Inner padding of form fields (12 horizontal, 14 vertical).
  static const EdgeInsets fieldContentPadding =
      EdgeInsets.symmetric(horizontal: 12, vertical: 14);

  /// Filled, borderless form field with the 2px primary focus ring.
  static InputDecoration fieldDecoration(
    bool isDark, {
    String? hintText,
    Widget? prefixIcon,
    Widget? suffixIcon,
    bool hasError = false,
  }) {
    final idle = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      borderSide: hasError
          ? const BorderSide(color: StatusColors.statusRed, width: 1)
          : restingBorderSide(isDark),
    );
    return InputDecoration(
      isDense: true,
      contentPadding: fieldContentPadding,
      hintText: hintText,
      hintStyle: fieldHintStyle(isDark),
      prefixIcon: prefixIcon,
      prefixIconConstraints: const BoxConstraints(minWidth: 22, minHeight: 22),
      suffixIcon: suffixIcon,
      suffixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      filled: true,
      fillColor: inputFill(isDark),
      border: idle,
      enabledBorder: idle,
      disabledBorder: idle,
      errorBorder: idle,
      focusedErrorBorder: idle,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: primaryColor, width: 2),
      ),
      errorStyle: const TextStyle(height: 0, fontSize: 0),
    );
  }

  /// Light mode theme configuration.
  ///
  /// Includes:
  /// • Manrope font
  /// • Seed-based color scheme
  /// • Light scaffold background
  /// • Styled AppBar, Buttons and Inputs
  static ThemeData lightTheme = ThemeData(
    brightness: Brightness.light,
    primaryColor: primaryColor,
    fontFamily: GoogleFonts.manrope().fontFamily,
    colorScheme: ColorScheme.fromSeed(
      seedColor: primaryColor,
      brightness: Brightness.light,
      primary: primaryColor,
      secondary: secondaryColor,
      surface: Colors.white,
      surfaceTint: Colors.transparent,
    ),
    scaffoldBackgroundColor: scaffoldBackground,
    checkboxTheme: checkboxTheme,
    cardTheme: _cardTheme(white),
    appBarTheme: const AppBarTheme(
      backgroundColor: primaryColor,
      foregroundColor: Colors.white,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        shadowColor: Colors.transparent,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        elevation: 0,
        shadowColor: Colors.transparent,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        elevation: 0,
        shadowColor: Colors.transparent,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        elevation: 0,
        shadowColor: Colors.transparent,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        elevation: 0,
        shadowColor: Colors.transparent,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      disabledElevation: 0,
    ),
    dialogTheme: DialogThemeData(
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide.none,
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: primaryColor,
      selectionColor: primaryColor.withValues(alpha: 0.25),
      selectionHandleColor: primaryColor,
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: primaryColor, width: 2),
      ),
    ),
    popupMenuTheme: const PopupMenuThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 4,
    ),
  );

  /// Dark mode theme configuration.
  ///
  /// Optimized for low-light UI with:
  /// • Dark scaffold background
  /// • Same brand color identity
  /// • Consistent component styling
  static ThemeData darkTheme = ThemeData(
    brightness: Brightness.dark,
    primaryColor: primaryColor,
    fontFamily: GoogleFonts.manrope().fontFamily,
    colorScheme: ColorScheme.fromSeed(
      seedColor: primaryColor,
      brightness: Brightness.dark,
      primary: primaryColor,
      secondary: secondaryColor,
      // Neutral dark surfaces: the seeded defaults are tinted red by the
      // brand colour.
      surface: darkSurface,
      onSurface: Colors.white,
      surfaceTint: Colors.transparent,
    ),
    scaffoldBackgroundColor: darkScaffold,
    checkboxTheme: checkboxTheme,
    cardTheme: _cardTheme(Colors.grey[850]!),
    appBarTheme: const AppBarTheme(
      backgroundColor: primaryColor,
      foregroundColor: Colors.white,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        shadowColor: Colors.transparent,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        elevation: 0,
        shadowColor: Colors.transparent,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        elevation: 0,
        shadowColor: Colors.transparent,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        elevation: 0,
        shadowColor: Colors.transparent,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        elevation: 0,
        shadowColor: Colors.transparent,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      disabledElevation: 0,
    ),
    dialogTheme: DialogThemeData(
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      backgroundColor: darkSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide.none,
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: primaryColor,
      selectionColor: primaryColor.withValues(alpha: 0.25),
      selectionHandleColor: primaryColor,
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: primaryColor, width: 2),
      ),
    ),
    popupMenuTheme: const PopupMenuThemeData(
      color: Color(0xFF2C2C2E),
      surfaceTintColor: Colors.transparent,
      elevation: 4,
    ),
  );
}

/// Radius scale shared by every Mobo app.
class AppRadius {
  const AppRadius._();

  /// Smallest radius (4): small chip corners and tiny accents.
  static const double xs = 4;
  /// Compact radius (5): status dropdowns and icon-button containers.
  static const double compact = 5;
  /// Segment radius (6): small tab and segment chips.
  static const double segment = 6;
  /// Small radius (8): dropdown and filter controls, popup menus.
  static const double sm = 8;
  /// Numeric radius (10): segmented view selectors and quantity fields.
  static const double numeric = 10;

  /// Default radius — cards, list tiles, buttons, text fields.
  static const double md = 12;
  /// Large radius (16): bottom sheets, panels, kanban columns and grouped section headers.
  static const double lg = 16;
  /// Status badge radius (18).
  static const double badge = 18;
  /// Pill radius (20): pill buttons, chips, dialogs and counter pills.
  static const double pill = 20;
  /// Tall bottom sheet radius (28), used rarely.
  static const double sheetTall = 28;
}

/// Layout constants shared across screens.
class AppSpacing {
  const AppSpacing._();

  /// Bottom padding of a scrolling list with a floating action button over
  /// it: the button's 56px height, its 16px margin and a 16px gap, so the last
  /// card can scroll up clear of the button instead of ending under it.
  static const double fabClearance = 88;

  /// Padding of a list under the search/filter toolbar: the 16px side inset,
  /// a little room above the first card and [fabClearance] under the last.
  static const EdgeInsets listPadding =
      EdgeInsets.fromLTRB(16, 4, 16, fabClearance);

  /// Gap between two cards in a list.
  static const double cardGap = 12;
}

/// Shadow tokens. Depth comes only from these, never from Material elevation.
class AppShadows {
  const AppShadows._();

  /// Standard "flat card" shadow — list items, list-style cards, form cards.
  static const BoxShadow cardShadow = BoxShadow(
    color: Color(0x0D000000),
    offset: Offset(0, 6),
    blurRadius: 16,
    spreadRadius: 2,
  );

  /// Bigger surfaces like chart containers or dropdown panels.
  static BoxShadow panelShadow(bool isDark) => BoxShadow(
        color: isDark ? Colors.black26 : Colors.black.withValues(alpha: 0.08),
        blurRadius: 12,
        offset: const Offset(0, 4),
      );

  /// Soft shadow for the list search bar and its filter button only.
  static const BoxShadow searchShadow = BoxShadow(
    color: Color(0x0A000000),
    offset: Offset(3, 11),
    blurRadius: 8.5,
    spreadRadius: -3,
  );

  /// [cardShadow] as a list, ready for `BoxDecoration.boxShadow`.
  static const List<BoxShadow> card = <BoxShadow>[cardShadow];
  /// [searchShadow] as a list, ready for `BoxDecoration.boxShadow`.
  static const List<BoxShadow> search = <BoxShadow>[searchShadow];
  /// Returns [panelShadow] as a list, ready for `BoxDecoration.boxShadow`.
  static List<BoxShadow> panel(bool isDark) => <BoxShadow>[panelShadow(isDark)];
}

/// Centralized status badge color system matching the Mobo Figma design.
///
/// Badge spec:
/// - Color: the semantic colour at 12% opacity as background
/// - Radius: 18px
/// - Padding: 10px horizontal, 4px vertical
/// - Text: same color as background base color, weight w600, size 11
class StatusColors {
  /// Figma green — used for: approved, sale, posted, won, planned
  static const Color statusGreen = Color(0xFF00A63E);

  /// Blue — used for: sent, qualified, proposal
  static const Color statusBlue = Color(0xFF3B82F6);

  /// Orange — used for: draft, in-progress
  static const Color statusOrange = Color(0xFFF97316);

  /// Red — used for: cancel, lost
  static const Color statusRed = Color(0xFFEF4444);

  /// Teal — used for: locked/done
  static const Color statusTeal = Color(0xFF14B8A6);

  /// Grey — used for: unknown/default
  static const Color statusGrey = Color(0xFF6B7280);

  /// Returns the semantic [Color] for a quotation/invoice [state] string.
  static Color getStatusColor(String? state) {
    switch (state?.toString().toLowerCase()) {
      case 'sale':
      case 'posted':
      case 'paid':
      case 'won':
      case 'planned':
        return statusGreen;
      case 'sent':
      case 'qualified':
      case 'proposition':
        return statusBlue;
      case 'draft':
        return statusOrange;
      case 'done':
      case 'locked':
        return statusTeal;
      case 'cancel':
      case 'lost':
        return statusRed;
      default:
        return statusGrey;
    }
  }

  /// Returns the semantic [Color] for an opportunity stage name.
  static Color getStageColor(String stageName) {
    final lower = stageName.toLowerCase();
    if (lower.contains('won') || lower.contains('closed')) return statusGreen;

    if (lower.contains('new') ||
        lower.contains('qualified') ||
        lower.contains('proposal')) {
      return statusBlue;
    }

    if (lower.contains('lost') || lower.contains('cancel')) return statusRed;
    if (lower.contains('draft')) return statusOrange;

    return statusOrange;
  }

  /// Builds a Mobo-style status badge matching the Figma design.
  ///
  /// - Radius: 18px
  /// - Padding: 10px horizontal, 4px vertical
  /// - Background: [color] at 12% opacity
  /// - Text: [color]
  ///
  /// The status colour shows in both themes, as in the Events app, so a
  /// state reads the same in light and dark mode. [isDark] is kept for
  /// existing callers and no longer changes the look.
  static Widget buildStatusBadge(
    String label,
    Color color, {
    bool isDark = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
          letterSpacing: 0.1,
        ),
      ),
    );
  }
}
