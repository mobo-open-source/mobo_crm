import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobo_crm/models/LoginPage/session_model.dart';
import 'package:mobo_crm/utils/globals.dart';
import 'package:odoo_rpc/odoo_rpc.dart';
import 'package:provider/provider.dart';
import '../../screens/quotation/provider/quotation_view_provider.dart';
import '../../screens/customers/provider/customer_data_provider.dart';
import '../../utils/app_theme.dart';

/// Represents a single filter option (checkbox, chip, dropdown, range, etc.)
class FilterOption {
  /// Label shown for the option.
  final String title;
  /// Whether the option is currently checked or selected.
  bool value;
  /// Kind of control to render (`checkbox` by default; `multi_select`, `range` and `date_range` carry extra data).
  final String? type;
  /// Choices offered by a `multi_select` option, or null for other types.
  final List<Map<String, dynamic>>? options;
  /// Slider bounds (`min`, `max`) for a `range` option, or null for other types.
  final Map<String, dynamic>? rangeData;
  /// Current choice of a `multi_select`, `range` or `date_range` option, or null when nothing is chosen.
  dynamic selectedValue;

  FilterOption({
    required this.title,
    required this.value,
    this.type = 'checkbox',
    this.options,
    this.rangeData,
    this.selectedValue,
  });
}

/// Logical grouping of related filter options (e.g. "Status", "Date", "Salesperson")
class FilterGroup {
  /// Heading of the group.
  final String title;
  /// Options belonging to the group.
  final List<FilterOption> options;
  /// Whether the group is expanded in the sheet.
  bool isExpanded;

  FilterGroup({
    required this.title,
    required this.options,
    this.isExpanded = false,
  });
}

/// Advanced filter bottom sheet with tabs: Filters + Group By
///
/// Supports:
///   • Predefined filter groups (checkboxes/chips)
///   • Group by options (single selection + "None")
///   • Custom domain-style filters via AddCustomFilterDialog
///   • Active selection chips with remove functionality
///   • Clear All + Apply actions
///
/// Designed mainly for list views (quotations, customers, invoices, etc.)
class PremiumFilterBottomSheet extends StatefulWidget {
  final List<FilterGroup> filterGroups;
  final List<FilterGroup> groupByOptions;
  final List<FilterGroup> customFilterGroups;
  final Function(Map<String, dynamic>) onApply;
  final String title;
  final Color primaryColor;
  final bool clearAll;
  final OdooClient? client;
  final SessionModel? session;
  final String model;

  const PremiumFilterBottomSheet({
    super.key,
    required this.filterGroups,
    this.groupByOptions = const [],
    this.customFilterGroups = const [],
    required this.onApply,
    this.clearAll = true,
    this.title = 'Filters',
    this.primaryColor = AppStyle.primaryColor,
    this.client,
    this.session,
    this.model = 'sale.order',
  });

  /// Convenience method to show the bottom sheet
  static void show({
    required BuildContext context,
    required List<FilterGroup> filterGroups,
    List<FilterGroup> groupByOptions = const [],
    List<FilterGroup> customFilterGroups = const [],
    required Function(Map<String, dynamic>) onApply,
    String title = 'Filters',
    Color primaryColor = AppStyle.primaryColor,
    OdooClient? client,
    SessionModel? session,
    String model = 'sale.order',
  }) {
    showModalBottomSheet(
      isScrollControlled: true,
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return PremiumFilterBottomSheet(
          filterGroups: filterGroups,
          groupByOptions: groupByOptions,
          customFilterGroups: customFilterGroups,
          onApply: onApply,
          title: title,
          primaryColor: primaryColor,
          client: client,
          session: session,
          model: model,
        );
      },
    );
  }

  @override
  State<PremiumFilterBottomSheet> createState() =>
      _PremiumFilterBottomSheetState();
}

/// Manages state and UI for the premium filter bottom sheet
class _PremiumFilterBottomSheetState extends State<PremiumFilterBottomSheet>
    with TickerProviderStateMixin {
  /// Side inset shared by everything in the sheet (the Filter / Group By
  /// switch's margin), so the title, chips, Group By rows and buttons all
  /// start and end on the same line.
  static const double _inset = 16;

  /// Working copy of the filter groups; edits stay here until the user taps Apply.
  late List<FilterGroup> _tempFilterGroups;
  /// Working copy of the group-by options; edits stay here until the user taps Apply.
  late List<FilterGroup> _tempGroupByOptions;
  /// Working copy of the custom (domain-style) filter groups, including their selected values.
  List<FilterGroup> _tempCustomFilterGroups = [];

  /// Controls the Filter / Group By tab switch.
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      setState(() {});
    });

    _tempFilterGroups = widget.filterGroups.map((group) {
      return FilterGroup(
        title: group.title,
        isExpanded: group.isExpanded,
        options: group.options.map((option) {
          return FilterOption(
            title: option.title,
            value: option.value,
          );
        }).toList(),
      );
    }).toList();

    _tempGroupByOptions = widget.groupByOptions.map((group) {
      return FilterGroup(
        title: group.title,
        isExpanded: group.isExpanded,
        options: group.options.map((option) {
          return FilterOption(
            title: option.title,
            value: option.value,
          );
        }).toList(),
      );
    }).toList();

    if (widget.customFilterGroups.isNotEmpty) {
      _tempCustomFilterGroups = widget.customFilterGroups.map((group) {
        return FilterGroup(
          title: group.title,
          isExpanded: group.isExpanded,
          options: group.options.map((option) {
            return FilterOption(
              title: option.title,
              value: option.value,
              type: option.type,
              options: option.options,
              rangeData: option.rangeData,
              selectedValue: option.selectedValue,
            );
          }).toList(),
        );
      }).toList();
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  /// Collects all current filter & group-by selections into a flat key-value map
  /// Keys are usually `group_title_option_title` pattern
  Map<String, dynamic> _collectValues() {
    Map<String, dynamic> result = {};

    for (var group in _tempFilterGroups) {
      String groupPrefix = '${group.title.toLowerCase().replaceAll(' ', '_')}_';
      for (var option in group.options) {
        String key = option.title.toLowerCase().replaceAll(' ', '_');
        result['$groupPrefix$key'] = option.value;
      }
    }

    for (var group in _tempGroupByOptions) {
      String groupPrefix = '${group.title.toLowerCase().replaceAll(' ', '_')}_';
      for (var option in group.options) {
        String key = option.title.toLowerCase().replaceAll(' ', '_');
        result['$groupPrefix$key'] = option.value;
      }
    }

    for (var group in _tempCustomFilterGroups) {
      String groupPrefix = '${group.title.toLowerCase().replaceAll(' ', '_')}_';
      for (var option in group.options) {
        String key = option.title.toLowerCase().replaceAll(' ', '_');
        if (option.type == 'multi_select' ||
            option.type == 'range' ||
            option.type == 'date_range') {
          if (option.selectedValue != null) {
            result['$groupPrefix${key}_selected'] = option.selectedValue;
          }
        } else {
          result['$groupPrefix$key'] = option.value;
        }
      }
    }

    return result;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: MediaQuery.of(context).size.height * 0.8,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.grey[50],
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.only(top: 12, bottom: 8),
            child: Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[700] : Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
          _buildHeader(),
          _buildTabBar(),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildFiltersTab(),
                _buildGroupByTab(),
              ],
            ),
          ),
          _buildBottomActions(),
        ],
      ),
    );
  }

  /// Builds the sheet title row with a close button.
  Widget _buildHeader() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.fromLTRB(_inset, 0, _inset, 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Filter & Group By',
              style: TextStyle(
                color: isDark ? Colors.white : Colors.black87,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(
              Icons.close,
              color: isDark ? Colors.white70 : Colors.black54,
            ),
            // A 32px tap box: the default 48px one padded the row by 12
            // above and below the title.
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 32, height: 32),
            splashRadius: 20,
          ),
        ],
      ),
    );
  }

  /// The "Active Filters" heading and chips, or null when nothing is active.
  Widget? _buildActiveSelections() {
    Map<String, int> filterCounts = {};
    List<Widget> activeChips = [];

    for (var group in _tempFilterGroups) {
      int count = 0;

      for (var option in group.options) {
        if (option.value == true) {
          count++;
        }
      }

      if (count > 0) {
        filterCounts[group.title] = count;
      }
    }

    filterCounts.forEach((title, count) {
      activeChips.add(
        _buildActiveChip(
          label: '$title ($count)',
          type: 'filter',
          onRemove: () {
            setState(() {
              for (var group in _tempFilterGroups) {
                if (group.title == title) {
                  for (var opt in group.options) {
                    opt.value = false;
                  }
                }
              }
            });
          },
        ),
      );
    });

    try {
      final quotationProvider =
          Provider.of<QuotationViewProvider>(context, listen: false);
      if (quotationProvider.hasCustomFilters) {
        activeChips.add(_buildActiveChip(
          label: 'Custom Filters',
          type: 'custom',
          onRemove: () {
            quotationProvider.clearCustomFilters();
          },
        ));
      }
    } catch (_) {}

    try {
      final customerProvider =
          Provider.of<CustomerDataProvider>(context, listen: false);
      if (customerProvider.hasCustomFilters) {
        activeChips.add(_buildActiveChip(
          label: 'Custom Filters',
          type: 'custom',
          onRemove: () {
            customerProvider.clearCustomFilters();
          },
        ));
      }
    } catch (_) {}

    if (activeChips.isEmpty) return null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text(
          'Active Filters',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: widget.primaryColor,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: activeChips,
        ),
      ],
    );
  }

  /// Builds a removable chip summarising one active selection; [type] says which kind it is and [onRemove] clears it.
  Widget _buildActiveChip({
    required String label,
    required String type,
    required VoidCallback onRemove,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // The × takes the label's colour. Mobo text is hard to read on the dark
    // sheet, so both are white there.
    final chipColor = isDark ? Colors.white : widget.primaryColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: widget.primaryColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: widget.primaryColor.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: chipColor,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: onRemove,
            child: Icon(Icons.close, size: 14, color: chipColor),
          ),
        ],
      ),
    );
  }

  /// Builds the Filter / Group By tab switch.
  Widget _buildTabBar() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: _inset),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[900] : Colors.grey[100],
        borderRadius: BorderRadius.circular(12),
      ),
      child: TabBar(
        controller: _tabController,
        indicator: BoxDecoration(
          color: widget.primaryColor,
          borderRadius: BorderRadius.circular(10),
        ),
        indicatorPadding: const EdgeInsets.all(4),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelColor: Colors.white,
        unselectedLabelColor: isDark ? Colors.grey[500] : Colors.grey[600],
        // TabBar applies these as-is, without the theme's font.
        labelStyle: GoogleFonts.manrope(
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
        unselectedLabelStyle: GoogleFonts.manrope(
          fontWeight: FontWeight.w500,
          fontSize: 14,
        ),
        splashFactory: NoSplash.splashFactory,
        overlayColor: WidgetStateProperty.all(Colors.transparent),
        tabs: const [
          Tab(height: 48, text: 'Filter'),
          Tab(height: 48, text: 'Group By'),
        ],
        onTap: (index) {
          setState(() {});
        },
      ),
    );
  }

  /// Spaced as mobo Events' filter tab: the first heading 16 below the tabs,
  /// the others 24 below the chips before them, and 12 under the last chips.
  Widget _buildFiltersTab() {
    final active = _buildActiveSelections();
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(_inset, 0, _inset, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (active != null) active,
          ...List.generate(_tempFilterGroups.length, (groupIndex) {
            return _buildFilterGroup(
              groupIndex,
              top: groupIndex == 0 && active == null ? 16 : 24,
            );
          }),
        ],
      ),
    );
  }

  /// Builds the Group By tab: a "None" row followed by one row per group-by option.
  Widget _buildGroupByTab() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? const Color(0xFF1E1E1E) : Colors.grey[50],
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: _inset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 20),
            Text(
              'Group by',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.grey[200] : Colors.grey[800],
              ),
            ),
            const SizedBox(height: 20),
            _buildNoneGroupByOption(),
            const SizedBox(height: 10),
            Divider(
              height: 1,
              thickness: 1,
              color: isDark ? Colors.grey[700] : Colors.grey[300],
            ),
            const SizedBox(height: 10),
            ...List.generate(_tempGroupByOptions.length, (groupIndex) {
              return _buildGroupByGroup(groupIndex);
            }),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  /// Builds the "None" row, selected while no group-by option is on; tapping it clears every group-by selection.
  Widget _buildNoneGroupByOption() {
    bool isNoneSelected = true;
    for (var group in _tempGroupByOptions) {
      for (var option in group.options) {
        if (option.value == true) {
          isNoneSelected = false;
          break;
        }
      }
      if (!isNoneSelected) break;
    }

    return _GroupByRow(
      title: 'None',
      description: 'Display as a simple list',
      selected: isNoneSelected,
      onTap: () {
        setState(() {
          for (var group in _tempGroupByOptions) {
            for (var option in group.options) {
              option.value = false;
            }
          }
        });
      },
    );
  }

  /// Every group, date ones included, is a row of chips. The date groups
  /// ("Creation Date", "Closing Date") hold month options — this month, last
  /// month, two months ago — which is all the screens can filter on. They
  /// used to be drawn as a From and a To date picker that only switched a
  /// month on: the picked dates were dropped, and in October both pickers
  /// matched the same option ("Oc*to*ber" contains "to"), so they showed
  /// the same date twice.
  Widget _buildFilterGroup(int groupIndex, {required double top}) {
    return _buildNonExpandableGroup(
      _tempFilterGroups[groupIndex],
      groupIndex,
      top: top,
    );
  }

  /// Builds the group at [groupIndex] as a titled block of option chips, with [top] padding above the title.
  Widget _buildNonExpandableGroup(
    FilterGroup group,
    int groupIndex, {
    double top = 24,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: top, bottom: 12),
          child: Text(
            group.title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.grey[400] : Colors.grey[600],
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: group.options.asMap().entries.map((entry) {
            final optionIndex = entry.key;
            return _buildChipOption(groupIndex, optionIndex);
          }).toList(),
        ),
      ],
    );
  }

  /// Builds the selectable chip for one option of a filter group.
  Widget _buildChipOption(int groupIndex, int optionIndex) {
    final option = _tempFilterGroups[groupIndex].options[optionIndex];
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // An option at rest: in dark mode a neutral grey box with white text and
    // a grey outline, since the pale Mobo wash that suits the light sheet
    // glows pink on a dark one.
    return ChoiceChip(
      label: Text(
        option.title,
        style: TextStyle(
          fontSize: 13,
          fontWeight:
              option.value || isDark ? FontWeight.w600 : FontWeight.w400,
          color: option.value || isDark ? Colors.white : Colors.black87,
        ),
      ),
      selected: option.value,
      selectedColor: widget.primaryColor,
      backgroundColor: isDark ? AppTheme.darkOptionFill : AppTheme.primaryWash,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: option.value
              ? widget.primaryColor
              : (isDark ? AppTheme.darkOptionBorder : Colors.grey[300]!),
        ),
      ),
      onSelected: (val) {
        setState(() {
          option.value = val;
        });
      },
      showCheckmark: false,
    );
  }

  /// Builds the footer with the Clear All and Apply buttons.
  Widget _buildBottomActions() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: EdgeInsets.only(
        left: _inset,
        right: _inset,
        bottom: 16 + MediaQuery.of(context).padding.bottom,
        top: 16,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.darkSurface : Colors.grey[50],
        border: Border(
          top: BorderSide(
            color: isDark ? Colors.grey[800]! : Colors.grey[200]!,
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 1,
            child: SizedBox(
              height: 48,
              child: OutlinedButton(
                onPressed: () {
                  if (mounted) {
                    setState(() {
                      for (var group in _tempFilterGroups) {
                        for (var option in group.options) {
                          option.value = false;
                          if (option.type == 'range' ||
                              option.type == 'date_range' ||
                              option.title.toLowerCase().contains('date')) {
                            option.selectedValue = null;
                          }
                        }
                      }
                      for (var group in _tempGroupByOptions) {
                        for (var option in group.options) {
                          option.value = false;
                        }
                      }
                    });
                  }
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: widget.primaryColor,
                  side: BorderSide(color: widget.primaryColor, width: 1.5),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Clear All',
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 1,
            child: SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: () {
                  Map<String, dynamic> filterValues = _collectValues();
                  widget.onApply(filterValues);
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: widget.primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: const Text(
                  'Apply',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Builds the rows for every option of the group-by group at [groupIndex].
  Widget _buildGroupByGroup(int groupIndex) {
    final group = _tempGroupByOptions[groupIndex];

    return Column(
      children: List.generate(group.options.length, (optionIndex) {
        return _buildGroupByOption(groupIndex, optionIndex);
      }),
    );
  }

  /// Builds the row for one group-by option, with a short description; the "None" option is skipped because it has its own row.
  Widget _buildGroupByOption(int groupIndex, int optionIndex) {
    final group = _tempGroupByOptions[groupIndex];
    final option = group.options[optionIndex];
    if (option.title.toLowerCase() == 'none') {
      return const SizedBox.shrink();
    }

    String getDescription(String title) {
      switch (title.toLowerCase()) {
        case 'none':
          return 'Display as a simple list';
        case 'status':
          return 'Group by quotation status (Draft, Sent, Confirmed, etc.)';
        case 'customer':
          return 'Group by customer name';
        case 'salesperson':
          return 'Group by assigned salesperson';
        case 'order date':
          return 'Group by order creation date';
        case 'validity date':
          return 'Group by quotation expiry date';
        default:
          return 'Group by ${title.toLowerCase()}';
      }
    }

    return _GroupByRow(
      title: option.title,
      description: getDescription(option.title),
      selected: option.value,
      onTap: () {
        if (mounted) {
          setState(() {
            for (var grp in _tempGroupByOptions) {
              for (var opt in grp.options) {
                opt.value = false;
              }
            }
            option.value = true;
          });
        }
      },
    );
  }
}

/// A group-by choice, as in mobo Events: a radio, the option's name and a line
/// on what it does. The whole row is the target, not just the radio.
class _GroupByRow extends StatelessWidget {
  final String title;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  const _GroupByRow({
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(
            children: [
              _RadioMark(selected: selected),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.secondaryLabelColor(isDark),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The radio mark, drawn rather than Material's [Radio], whose unselected
/// ring takes a pink-tinted colour from the Mobo-seeded theme: a neutral grey
/// ring until picked, then Mobo with a centre dot.
class _RadioMark extends StatelessWidget {
  final bool selected;

  const _RadioMark({required this.selected});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeInOut,
      width: 20,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected
              ? AppTheme.primaryColor
              : AppTheme.secondaryLabelColor(isDark),
          width: selected ? 2 : 1.5,
        ),
      ),
      child: AnimatedScale(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeInOut,
        scale: selected ? 1 : 0,
        child: Container(
          width: 10,
          height: 10,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AppTheme.primaryColor,
          ),
        ),
      ),
    );
  }
}

/// Simple single-selection bottom sheet (used for graph period/filter selection)
///
/// Example usage: select "This Month", "Last Quarter", "Custom Range", etc.
class FilterBottomSheet extends StatefulWidget {
  final List<String> filters;
  final Function(String) onApply;
  final String selectedFilter;
  final String title;
  final Color primaryColor;

  const FilterBottomSheet({
    super.key,
    required this.filters,
    required this.onApply,
    required this.selectedFilter,
    this.title = 'Select Filter',
    this.primaryColor = AppStyle.primaryColor,
  });

  /// Static convenience method to display the sheet
  static void show({
    required BuildContext context,
    required List<String> filters,
    required Function(String) onApply,
    required String selectedFilter,
    String title = 'Select Filter',
    Color primaryColor = AppStyle.primaryColor,
  }) {
    showModalBottomSheet(
      isScrollControlled: true,
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return FilterBottomSheet(
          filters: filters,
          onApply: onApply,
          selectedFilter: selectedFilter,
          title: title,
          primaryColor: primaryColor,
        );
      },
    );
  }

  @override
  State<FilterBottomSheet> createState() => _FilterBottomSheetState();
}

/// Internal model for simple filter options (used only in FilterBottomSheet)
class GraphFilterOption {
  /// Label of the option.
  final String title;
  /// Whether the option is the current choice.
  bool isSelected;

  GraphFilterOption({
    required this.title,
    this.isSelected = false,
  });
}

/// State for [FilterBottomSheet]: holds the options and applies the tapped one immediately.
class _FilterBottomSheetState extends State<FilterBottomSheet> {
  /// Options built from [FilterBottomSheet.filters], with the current selection flagged.
  late List<GraphFilterOption> _tempFilters;

  @override
  void initState() {
    super.initState();
    _tempFilters = widget.filters.map((filter) {
      return GraphFilterOption(
        title: filter,
        isSelected: filter == widget.selectedFilter,
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 20,
            offset: Offset(0, -5),
            spreadRadius: 1,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: EdgeInsets.only(top: 12, bottom: 8),
            child: Center(
              child: Container(
                width: 50,
                height: 4,
                decoration: BoxDecoration(
                  color: widget.primaryColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ),
          _buildHeader(),
          Flexible(
            child: SingleChildScrollView(
              physics: BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: List.generate(_tempFilters.length, (index) {
                  return _buildOptionTile(index);
                }),
              ),
            ),
          ),
          SizedBox(height: MediaQuery.of(context).padding.bottom + 16),
        ],
      ),
    );
  }

  /// Builds the title row of the sheet.
  Widget _buildHeader() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            widget.title,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white : Colors.black,
            ),
          ),
        ],
      ),
    );
  }

  /// Builds the tappable row for the option at [index]; tapping selects it, calls `onApply` and closes the sheet.
  Widget _buildOptionTile(int index) {
    final option = _tempFilters[index];
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: option.isSelected
            ? widget.primaryColor.withValues(alpha: 0.08)
            : Colors.transparent,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            setState(() {
              for (var i = 0; i < _tempFilters.length; i++) {
                _tempFilters[i].isSelected = (i == index);
              }
            });
            widget.onApply(option.title);
            Navigator.pop(context);
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: Duration(milliseconds: 200),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: option.isSelected
                        ? widget.primaryColor
                        : Colors.transparent,
                    border: Border.all(
                      color: option.isSelected
                          ? widget.primaryColor
                          : widget.primaryColor.withValues(alpha: 0.4),
                      width: 2,
                    ),
                  ),
                  child: option.isSelected
                      ? Icon(
                          Icons.check,
                          color: Colors.white,
                          size: 16,
                        )
                      : null,
                ),
                SizedBox(width: 16),
                Expanded(
                  child: Text(
                    option.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight:
                          option.isSelected ? FontWeight.w600 : FontWeight.w500,
                      color: option.isSelected
                          ? (isDark
                              ? Colors.white.withValues(alpha: 0.9)
                              : Colors.black.withValues(alpha: 0.9))
                          : (isDark
                              ? Colors.white.withValues(alpha: 0.6)
                              : Colors.black.withValues(alpha: 0.6)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
