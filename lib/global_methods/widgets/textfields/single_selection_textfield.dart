import 'package:cached_network_image/cached_network_image.dart';
import 'package:dropdown_search/dropdown_search.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../forms/mobo_dropdown_option_tile.dart';
import '../forms/mobo_dropdown_styles.dart';

/// Single-select searchable dropdown built on `dropdown_search`, over a fixed
/// list of items, with optional avatar images and a clear button.
///
/// Used for many2one-style fields in forms when all options are already loaded.
class SingleSelectSearchableDropdown<T> extends StatelessWidget {
  /// Selectable items, filtered by the popup's search box.
  final List<T> items;

  /// Returns the text shown for an item.
  final String Function(T) displayText;

  /// Called with the chosen item, or null when the clear button is pressed.
  final void Function(T?) onSelectionChanged;

  /// Field name shown as `Select <hintText>` placeholder.
  final String hintText;

  /// Accepted for API compatibility; the field always fills the available width.
  final double width;

  /// Whether the user may change the selection.
  final bool isEditable;

  /// Whether the selected item shows its image next to the name.
  final bool hasImage;

  /// Item that is selected; changes by the parent replace the selection.
  final T? initialValue;

  /// Accepted for API compatibility; not read by the current implementation.
  final bool showMessage;

  /// Accepted for API compatibility; not read by the current implementation.
  final String message;

  /// Returns the image URL of an item when [hasImage] is true; an empty string shows no image.
  final String Function(T)? imageUrl;

  /// Returns HTTP headers (e.g. the session cookie) for loading an item's image.
  final Map<String, String>? Function(T)? httpHeaders;

  /// Shows a clear (x) button once a value is picked and the field is
  /// editable; pressing it reports `null` through [onSelectionChanged], so
  /// the caller must empty its value there. On by default — turn it off only
  /// for a selection that has no empty state.
  final bool allowClear;

  const SingleSelectSearchableDropdown({
    super.key,
    required this.items,
    required this.displayText,
    required this.onSelectionChanged,
    required this.hintText,
    this.width = 300,
    this.isEditable = true,
    this.hasImage = false,
    this.initialValue,
    this.showMessage = false,
    this.message = 'Please enable edit mode',
    this.imageUrl,
    this.httpHeaders,
    this.allowClear = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: double.infinity,
      child: DropdownSearch<T>(
        items: items,
        selectedItem: initialValue,
        enabled: isEditable,
        dropdownButtonProps:
            MoboDropdownStyles.button(isDark, enabled: isEditable),
        clearButtonProps: MoboDropdownStyles.clearButton(isDark,
            visible: allowClear && isEditable),
        popupProps: PopupProps.menu(
          containerBuilder: MoboDropdownStyles.popupContainer,
          showSearchBox: true,
          menuProps: MoboDropdownStyles.menu(isDark),
          searchFieldProps: MoboDropdownStyles.searchField(isDark),
          emptyBuilder: (context, searchEntry) =>
              MoboDropdownStyles.empty(isDark),
          constraints: MoboDropdownStyles.popupConstraints,
          itemBuilder: (context, item, isSelected) => MoboDropdownOptionTile(
            title: displayText(item),
            isSelected: isSelected,
          ),
        ),
        dropdownDecoratorProps:
            MoboDropdownStyles.decorator(isDark, hintText: "Select $hintText"),
        onChanged: (value) {
          onSelectionChanged(value);
        },
        dropdownBuilder: (context, selectedItem) {
          if (selectedItem == null) {
            return MoboDropdownStyles.hint("Select $hintText", isDark);
          }

          if (!hasImage || imageUrl == null) {
            return MoboDropdownStyles.value(displayText(selectedItem), isDark,
                enabled: isEditable);
          }

          final imgUrl = imageUrl!(selectedItem);
          final itemName = displayText(selectedItem);
          final initial =
              itemName.isNotEmpty ? itemName[0].toUpperCase() : '?';
          return Row(
            children: [
              if (imgUrl.isNotEmpty)
                CachedNetworkImage(
                  imageUrl: imgUrl,
                  httpHeaders: httpHeaders?.call(selectedItem),
                  width: 32,
                  height: 32,
                  fit: BoxFit.cover,
                  imageBuilder: (context, imageProvider) => CircleAvatar(
                    backgroundImage: imageProvider,
                  ),
                  placeholder: (context, url) => Shimmer.fromColors(
                    baseColor: Colors.grey[300]!,
                    highlightColor: Colors.grey[100]!,
                    child: const CircleAvatar(radius: 16),
                  ),
                  errorWidget: (context, url, error) => CircleAvatar(
                    radius: 16,
                    backgroundColor: Colors.grey[400],
                    child: Text(
                      initial,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: MoboDropdownStyles.value(
                    displayText(selectedItem), isDark,
                    enabled: isEditable),
              ),
            ],
          );
        },
      ),
    );
  }
}
