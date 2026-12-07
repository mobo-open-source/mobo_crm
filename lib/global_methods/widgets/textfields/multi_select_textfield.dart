import 'package:flutter/material.dart';
import 'package:dropdown_search/dropdown_search.dart';

import '../../../core/company/widgets/mobo_checkbox.dart';
import '../../../utils/app_theme.dart';
import '../forms/mobo_dropdown_styles.dart';

/// A searchable multi-select dropdown for items of type [T] that shows the picked values as removable chips.
///
/// Used for many2many-style fields such as lead tags.
class MultiSelectSearchableDropdown<T> extends StatefulWidget {
  /// All selectable items; selected ones are listed first in the popup.
  final List<T> items;

  /// Returns the text shown for an item in chips and rows.
  final String Function(T) displayText;

  /// Called with the full list of selected items whenever it changes, including when a chip's (x) or the clear button is used.
  final void Function(List<T>) onSelectionChanged;

  /// Placeholder shown while nothing is selected.
  final String hintText;

  /// Width of the field; defaults to as wide as available.
  final double width;

  /// Accepted for API compatibility; the dropdown is always multi-select.
  final bool multiselectable;

  /// Whether the selection can be changed; when false the field is greyed and chips have no remove button.
  final bool iseditable;

  /// Items selected initially; a later change by the parent replaces the selection.
  final List<T>? initialValue;

  /// Returns a stable id for an item so items are compared by id instead of equality.
  final dynamic Function(T)? idSelector;

  /// Accepted for API compatibility; not read by the current implementation.
  final VoidCallback? onTap;

  const MultiSelectSearchableDropdown({
    super.key,
    required this.items,
    required this.displayText,
    required this.onSelectionChanged,
    required this.hintText,
    this.width = double.infinity,
    this.multiselectable = true,
    this.iseditable = true,
    this.initialValue,
    this.idSelector,
    this.onTap,
  });

  @override
  State<MultiSelectSearchableDropdown<T>> createState() =>
      _MultiSelectSearchableDropdownState<T>();
}

/// State for [MultiSelectSearchableDropdown]: keeps the local selection and the popup's search box.
class _MultiSelectSearchableDropdownState<T>
    extends State<MultiSelectSearchableDropdown<T>> {
  /// Items currently selected.
  late List<T> _selectedItems;

  /// Key of the inner `DropdownSearch`, used to close its popup from the Done button.
  final _key = GlobalKey<DropdownSearchState<T>>();

  /// Controller of the search box in the popup header; cleared when the popup opens or closes.
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedItems = List<T>.from(widget.initialValue ?? []);
  }

  @override
  void didUpdateWidget(MultiSelectSearchableDropdown<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialValue != oldWidget.initialValue) {
      setState(() {
        _selectedItems = List<T>.from(widget.initialValue ?? []);
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Returns a rounded outline border of [color] and [width] for the field's states.
  OutlineInputBorder _outline(Color color, double width) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: color, width: width),
      );

  /// Whether [a] and [b] are the same item, by `idSelector` when provided, otherwise by equality.
  bool _isSame(T a, T b) {
    if (widget.idSelector != null) {
      return widget.idSelector!(a) == widget.idSelector!(b);
    }
    return a == b;
  }

  /// Items reordered so that the selected ones come first, keeping the original order within each group.
  List<T> get _itemsSortedBySelection {
    final selected = _selectedItems;
    return [
      ...widget.items.where((item) => selected.any((s) => _isSame(s, item))),
      ...widget.items.where((item) => !selected.any((s) => _isSame(s, item))),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    const double headerHeight = 148;
    const double itemHeight = 52;
    const double maxPopupHeight = 380;
    final double calculatedHeight =
        headerHeight + (widget.items.length * itemHeight);
    final double popupHeight = calculatedHeight.clamp(180.0, maxPopupHeight);

    return SizedBox(
      width: widget.width,
      child: DropdownSearch<T>.multiSelection(
        key: _key,
        items: _itemsSortedBySelection,
        itemAsString: widget.displayText,
        selectedItems: _selectedItems,
        compareFn: widget.idSelector != null
            ? (a, b) => widget.idSelector!(a) == widget.idSelector!(b)
            : null,
        onBeforePopupOpening: (_) async {
          _searchController.clear();
          return true;
        },
        onChanged: (items) {
          setState(() => _selectedItems = items);
          widget.onSelectionChanged(items);
        },
        enabled: widget.iseditable,

        dropdownBuilder: (context, selectedItems) {
          const int maxVisible = 2;
          final visibleItems = selectedItems.take(maxVisible).toList();
          final extraCount = selectedItems.length - maxVisible;

          return Container(
            constraints: const BoxConstraints(minHeight: 32),
            alignment: Alignment.centerLeft,
            child: selectedItems.isEmpty
                ? Text(widget.hintText, style: AppTheme.fieldHintStyle(isDark))
                : Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ...visibleItems.map((item) {
                        // A pale chip in light mode, a deeper one in dark.
                        return Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: AppTheme.tagDecoration(isDark),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.displayText(item),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: AppTheme.tagForeground(isDark),
                                ),
                              ),
                              if (widget.iseditable) ...[
                                const SizedBox(width: 4),
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    final updated =
                                        List<T>.from(_selectedItems)
                                          ..removeWhere(
                                              (s) => _isSame(s, item));
                                    setState(
                                        () => _selectedItems = updated);
                                    widget.onSelectionChanged(updated);
                                  },
                                  child: Icon(
                                    Icons.close,
                                    size: 14,
                                    color: AppTheme.tagForeground(isDark),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      }),
                      // Plain text with no chip, so it reads as a count rather than one more value.
                      if (extraCount > 0)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          child: Text(
                            '+$extraCount more',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? Colors.white
                                  : AppTheme.primaryColor,
                            ),
                          ),
                        ),
                    ],
                  ),
          );
        },

        dropdownButtonProps:
            MoboDropdownStyles.button(isDark, enabled: widget.iseditable),
        // Empties the whole selection at once; the chips' own (x) remove one,
        // but only the first two are shown.
        clearButtonProps:
            MoboDropdownStyles.clearButton(isDark, visible: widget.iseditable),
        dropdownDecoratorProps: DropDownDecoratorProps(
          // Multi-select keeps a visible 1px border when idle.
          dropdownSearchDecoration: AppTheme.fieldDecoration(isDark).copyWith(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            enabledBorder: _outline(
                isDark ? Colors.grey[700]! : Colors.grey[300]!, 1),
            disabledBorder: _outline(
                isDark ? Colors.grey[700]! : Colors.grey[300]!, 1),
            border: _outline(
                isDark ? Colors.grey[700]! : Colors.grey[300]!, 1),
            focusedBorder: _outline(AppTheme.primaryColor, 1.5),
          ),
        ),

        popupProps: PopupPropsMultiSelection.menu(
          containerBuilder: MoboDropdownStyles.popupContainer,
          showSearchBox: false,
          searchFieldProps: TextFieldProps(controller: _searchController),
          showSelectedItems: true,
          menuProps: MoboDropdownStyles.menu(isDark),
          constraints: BoxConstraints(maxHeight: popupHeight),
          onItemAdded: (selectedItems, _) {
            final updated = List<T>.from(selectedItems);
            setState(() => _selectedItems = updated);
            widget.onSelectionChanged(updated);
          },
          onItemRemoved: (selectedItems, _) {
            final updated = List<T>.from(selectedItems);
            setState(() => _selectedItems = updated);
            widget.onSelectionChanged(updated);
          },
          validationWidgetBuilder: (context, __) => const SizedBox.shrink(),
          title: Container(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                    color: isDark ? Colors.grey[700]! : const Color(0xFFE0E0E0),
                    width: 0.8),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Text(
                    'Select Tags',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: TextField(
                    controller: _searchController,
                    cursorColor: AppTheme.primaryColor,
                    style: TextStyle(
                        fontSize: 14, color: AppTheme.valueColor(isDark)),
                    decoration: MoboDropdownStyles.searchDecoration(isDark),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: GestureDetector(
                      onTap: () {
                        _searchController.clear();
                        _key.currentState?.closeDropDownSearch();
                      },
                      child: const Text(
                        'Done',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          selectionWidget: (context, item, isSelected) =>
              const SizedBox.shrink(),
          itemBuilder: (context, item, isSelected) {
            return Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.displayText(item),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w400,
                        color: isSelected
                            ? AppTheme.primaryColor
                            : AppTheme.valueColor(isDark),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // The row itself toggles the item, so the box is display-only.
                  IgnorePointer(
                    child: MoboCheckbox(
                      value: isSelected,
                      onChanged: (_) {},
                      radius: AppRadius.xs,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
