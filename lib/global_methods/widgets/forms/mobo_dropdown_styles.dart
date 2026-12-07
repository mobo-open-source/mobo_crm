import 'package:dropdown_search/dropdown_search.dart';
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../utils/app_theme.dart';

/// Shared `dropdown_search` styling so every searchable dropdown looks like
/// the plain form text fields next to it.
class MoboDropdownStyles {
  const MoboDropdownStyles._();

  /// Returns the decorator for the closed field: the standard form field decoration with an optional [hintText].
  static DropDownDecoratorProps decorator(bool isDark, {String? hintText}) =>
      DropDownDecoratorProps(
        dropdownSearchDecoration:
            AppTheme.fieldDecoration(isDark, hintText: hintText),
      );

  /// Returns the arrow button props; the icon is dimmed to the hint colour when [enabled] is false.
  static DropdownButtonProps button(bool isDark, {bool enabled = true}) =>
      DropdownButtonProps(
        icon: Icon(
          HugeIcons.strokeRoundedArrowDown01,
          size: 22,
          color: enabled
              ? AppTheme.fieldIconColor(isDark)
              : AppTheme.hintColor(isDark),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      );

  /// The (x) that empties a picked value; only shown once something is picked.
  static ClearButtonProps clearButton(bool isDark, {bool visible = true}) =>
      ClearButtonProps(
        isVisible: visible,
        tooltip: 'Clear',
        icon: Icon(
          Icons.clear_rounded,
          size: 18,
          color: AppTheme.fieldIconColor(isDark),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      );

  /// Returns the popup menu props: themed surface, elevation 4 and large rounded corners.
  static MenuProps menu(bool isDark) => MenuProps(
        backgroundColor: AppTheme.surface(isDark),
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      );

  /// A `containerBuilder` for the popup: dropdown_search wraps every option
  /// in a plain InkWell, so pressing one flashes Material's grey. This tints
  /// that press Mobo instead.
  static Widget popupContainer(BuildContext context, Widget popup) {
    final press = AppTheme.primaryColor.withValues(alpha: 0.12);
    return Theme(
      data: Theme.of(context).copyWith(
        highlightColor: press,
        splashColor: press,
        hoverColor: AppTheme.primaryColor.withValues(alpha: 0.06),
      ),
      child: popup,
    );
  }

  /// Maximum height of the popup list.
  static const BoxConstraints popupConstraints =
      BoxConstraints(maxHeight: 320);

  /// Returns the decoration of the search box inside the popup: filled, with a search icon and a resting outline that turns primary on focus.
  static InputDecoration searchDecoration(bool isDark) => InputDecoration(
        isDense: true,
        hintText: 'Search...',
        hintStyle: TextStyle(fontSize: 14, color: AppTheme.hintColor(isDark)),
        filled: true,
        fillColor: isDark ? Colors.grey[850] : AppTheme.popupSearchFillLight,
        prefixIcon: const Icon(Icons.search, size: 20),
        prefixIconColor: Colors.grey,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        // The dark fill is the menu's own colour, so the box needs an outline.
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.numeric),
          borderSide: AppTheme.restingBorderSide(isDark),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.numeric),
          borderSide: AppTheme.restingBorderSide(isDark),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          borderSide:
              const BorderSide(color: AppTheme.primaryColor, width: 1.5),
        ),
      );

  /// Returns the props of the popup's search box, bound to the optional [controller].
  static TextFieldProps searchField(bool isDark,
          {TextEditingController? controller}) =>
      TextFieldProps(
        controller: controller,
        cursorColor: AppTheme.primaryColor,
        style: TextStyle(fontSize: 14, color: AppTheme.valueColor(isDark)),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        decoration: searchDecoration(isDark),
      );

  /// Text shown in the closed field before a value is picked.
  static Widget hint(String text, bool isDark) =>
      Text(text, style: AppTheme.fieldHintStyle(isDark));

  /// Text shown in the closed field once a value is picked.
  static Widget value(String text, bool isDark, {bool enabled = true}) => Text(
        text,
        overflow: TextOverflow.ellipsis,
        style: AppTheme.fieldValueStyle(isDark).copyWith(
          color: enabled ? null : AppTheme.hintColor(isDark),
        ),
      );

  /// Builds the centred spinner shown inside the popup while items load.
  static Widget loading() => const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: CircularProgressIndicator(
              strokeWidth: 2, color: AppTheme.primaryColor),
        ),
      );

  /// Builds the centred message shown when there are no options, [text] by default `No data found`.
  static Widget empty(bool isDark, [String text = 'No data found']) => Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            text,
            style: TextStyle(
                fontSize: 14, color: AppTheme.secondaryLabelColor(isDark)),
          ),
        ),
      );
}
