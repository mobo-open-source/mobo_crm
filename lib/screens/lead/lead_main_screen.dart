import 'package:mobo_crm/global_methods/widgets/active_filters_badge.dart';
import 'package:mobo_crm/global_methods/widgets/pagination_controls.dart';
import 'package:mobo_crm/utils/app_theme.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:mobo_crm/global_methods/bottom_sheets/filter_design_bottomsheet.dart';
import 'package:mobo_crm/global_methods/widgets/textfields/searchfield_widget.dart';
import 'package:mobo_crm/global_methods/widgets/transition/page_transition.dart';
import 'package:mobo_crm/global_methods/widgets/group_by_dropdown.dart';
import 'package:mobo_crm/initilisation.dart';
import 'package:mobo_crm/screens/lead/grouped_lead_list_view.dart';
import 'package:mobo_crm/screens/lead/new_lead_form.dart';
import 'package:mobo_crm/screens/lead/providers/lead_data_provider.dart';
import 'package:mobo_crm/screens/lead/lead_views.dart';
import 'package:mobo_crm/screens/lead/providers/lead_form_provider.dart';

import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/company/infrastructure/company_refresh_bus.dart';
import '../../core/company/providers/company_provider.dart';
import '../../core/company/widgets/company_selector_widget.dart';
import '../../services/storage_service.dart';
import '../../utils/globals.dart';
import '../../utils/snackbar.dart';
import '../others/configuration_screen.dart';

/// Main Leads hub screen.
///
/// Responsibilities:
/// - Displays leads in multiple views (List, Kanban, Calendar, Graph, Activity)
/// - Handles searching, filtering, grouping, and view switching
/// - Listens for company changes and refreshes leads accordingly
/// - Provides quick access to create a new Lead
///
/// Integrates with:
/// - [LeadDataProvider] for fetching and grouping leads
/// - [OdooClientManager] for session/client access
/// - [LeadFormProvider] for lead form state
/// - [CompanyRefreshBus] to react to company switches
class LeadMainScreen extends StatefulWidget {
  /// Whether the screen loads the lead list itself on creation; when false the parent is expected to have loaded it.
  final bool isCustom;

  const LeadMainScreen({super.key, this.isCustom = true});

  @override
  LeadMainScreenState createState() => LeadMainScreenState();
}

/// State for [LeadMainScreen].
///
/// Manages:
/// - Filter flags (status, stage, activity, dates, archived, custom)
/// - Selected view index (List / Kanban / Calendar / Graph / Activity)
/// - Debounced search input
/// - Company change subscription
///
/// Acts as the coordinator between UI controls and [LeadDataProvider].
class LeadMainScreenState extends State<LeadMainScreen> {
  /// Whether a closing-date (`date_closed`) filter group has any option selected; keeps that group expanded in the filter sheet.
  bool hasClosingDateFilters = false;
  /// Whether any status filter (my activities, unassigned, partner assigned) is on.
  bool hasLeadFilters = false;
  /// Whether a creation-date (`create_date`) filter group has any option selected; keeps that group expanded in the filter sheet.
  bool hasCreationDateFilters = false;
  /// Whether the "Lost" stage filter is on.
  bool hasStageFilters = false;
  /// Whether an activity-category filter (late, today or future) is active.
  bool hasActivityCategoryFilters = false;

  /// Filter flag: only leads without a salesperson.
  bool filterUnassigned = false;
  /// Filter flag: only leads that have a partner assigned. Not set by the filter sheet.
  bool filterPartnerAssigned = false;
  /// Filter flag: only leads with activities assigned to the current user.
  bool filterMyActivities = false;

  /// Filter flag: show lost leads.
  bool filterLost = false;
  /// Filter flag: show archived leads (`active = false`).
  bool filterArchived = false;
  /// Filter flag: leads created in the current month.
  bool filterCurrentMonth = false;
  /// Filter flag: leads created in the previous month.
  bool filterPreviousMonth = false;
  /// Filter flag: leads created two months ago.
  bool filterTwoMonthsAgo = false;

  /// Filter flag: leads closed in the previous month.
  bool filterPreviousMonthClose = false;
  /// Filter flag: leads closed two months ago.
  bool filterTwoMonthsAgoClose = false;
  /// Filter flag: leads closed in the current month.
  bool filterCurrentMonthClose = false;

  /// Filter flag: leads whose next activity is overdue.
  bool filterLateActivities = false;
  /// Filter flag: leads whose next activity is due today.
  bool filterTodayActivities = false;
  /// Filter flag: leads whose next activity is planned for the future.
  bool filterFutureActivities = false;

  /// Custom filter rows chosen in the filter sheet; sent to the server as an Odoo domain when [hasCustomFilters] is true.
  List<dynamic> customFilters = [];
  /// Whether [customFilters] is non-empty and should be applied to the lead query.
  bool hasCustomFilters = false;
  /// Subscription to [CompanyRefreshBus], cancelled in `dispose`.
  late final StreamSubscription _companySub;

  /// Resets all locally cached filter flags to their default (inactive) state.
  ///
  /// This clears:
  /// - Status, stage, activity category filters
  /// - Creation & closing date filters
  /// - Archived and custom filters
  ///
  /// Does NOT trigger a lead refresh by itself.
  void resetLocalFilterFlags() {
    setState(() {
      hasLeadFilters = false;
      hasActivityCategoryFilters = false;
      hasStageFilters = false;
      filterMyActivities = false;

      filterUnassigned = false;
      filterPartnerAssigned = false;

      filterLost = false;
      filterArchived = false;
      filterLateActivities = false;
      filterTodayActivities = false;
      filterFutureActivities = false;

      filterCurrentMonth = false;
      filterPreviousMonth = false;
      filterTwoMonthsAgo = false;
      hasCreationDateFilters = false;

      filterCurrentMonthClose = false;
      filterPreviousMonthClose = false;
      filterTwoMonthsAgoClose = false;
      hasClosingDateFilters = false;

      customFilters = [];
      hasCustomFilters = false;
    });
  }

  /// Clears the search text, every filter and the group-by, then reloads the
  /// first page: the way out of an empty "No results found" list.
  void clearFiltersGroupingAndSearch() {
    final provider = Provider.of<LeadDataProvider>(context, listen: false);
    // A search still waiting on its debounce would put the old text back.
    _debounce?.cancel();
    provider.searchController.clear();
    resetLocalFilterFlags();
    if (provider.currentGroupBy != GroupByOption.none) {
      provider.setGroupBy(GroupByOption.none);
    }
    provider.clearFilters(reload: true, context: context);
  }

  /// Opens the filter & group-by bottom sheet for Leads.
  ///
  /// Builds dynamic filter groups:
  /// - Status (My Activities, Unassigned)
  /// - Stages (Lost)
  /// - Activity Category (Late, Today, Future)
  /// - Creation Date (current / previous / two months ago)
  /// - Closing Date (current / previous / two months ago)
  /// - Archived
  ///
  /// Also provides "Group By" options that update [LeadDataProvider.currentGroupBy].
  ///
  /// On apply:
  /// - Updates local filter flags
  /// - Converts custom filters to Odoo domain format
  /// - Triggers a fresh lead fetch with active filters
  void showFilterBottomSheet(
      BuildContext context, OdooClientManager clientprovider) {
    final leadProvider = Provider.of<LeadDataProvider>(context, listen: false);

    DateTime now = DateTime.now();
    String currentMonth = DateFormat('MMMM yyyy').format(now);
    String previousMonth =
        DateFormat('MMMM yyyy').format(DateTime(now.year, now.month - 1, 1));
    String twoMonthsAgo =
        DateFormat('MMMM yyyy').format(DateTime(now.year, now.month - 2, 1));

    List<FilterGroup> filterGroups = [
      FilterGroup(
        title: "Status",
        options: [
          FilterOption(
            title: "My Activities",
            value: filterMyActivities,
          ),
          FilterOption(
            title: "Unassigned",
            value: filterUnassigned,
          ),
        ],
      ),
      FilterGroup(
        title: "Stages",
        options: [
          FilterOption(
            title: "Lost",
            value: filterLost,
          ),
        ],
      ),
      FilterGroup(
        title: "Activity Category",
        options: [
          FilterOption(
            title: "Late Activities",
            value: filterLateActivities,
          ),
          FilterOption(
            title: "Today Activities",
            value: filterTodayActivities,
          ),
          FilterOption(
            title: "Future Activities",
            value: filterFutureActivities,
          ),
        ],
      ),
      FilterGroup(
        title: "Creation Date",
        isExpanded: hasCreationDateFilters,
        options: [
          FilterOption(
            title: currentMonth,
            value: filterCurrentMonth,
          ),
          FilterOption(
            title: previousMonth,
            value: filterPreviousMonth,
          ),
          FilterOption(
            title: twoMonthsAgo,
            value: filterTwoMonthsAgo,
          ),
        ],
      ),
      FilterGroup(
        title: "Closing Date",
        isExpanded: hasClosingDateFilters,
        options: [
          FilterOption(
            title: currentMonth,
            value: filterCurrentMonthClose,
          ),
          FilterOption(
            title: previousMonth,
            value: filterPreviousMonthClose,
          ),
          FilterOption(
            title: twoMonthsAgo,
            value: filterTwoMonthsAgoClose,
          ),
        ],
      ),
      FilterGroup(
        title: "Archived",
        options: [
          FilterOption(
            title: "Archived",
            value: filterArchived,
          ),
        ],
      ),
    ];

    List<FilterGroup> groupByOptions = [
      FilterGroup(
        title: "Group By Options",
        isExpanded: true,
        options: [
          FilterOption(
            title: "None",
            value: leadProvider.currentGroupBy == GroupByOption.none,
          ),
          FilterOption(
            title: "Stage",
            value: leadProvider.currentGroupBy == GroupByOption.stage,
          ),
          FilterOption(
            title: "Salesperson",
            value: leadProvider.currentGroupBy == GroupByOption.salesperson,
          ),
          FilterOption(
            title: "Sales Team",
            value: leadProvider.currentGroupBy == GroupByOption.team,
          ),
          FilterOption(
            title: "Country",
            value: leadProvider.currentGroupBy == GroupByOption.country,
          ),
          FilterOption(
            title: "Creation Date",
            value: leadProvider.currentGroupBy == GroupByOption.createDate,
          ),
        ],
      ),
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => PremiumFilterBottomSheet(
        title: 'Filter Leads',
        primaryColor: AppStyle.primaryColor,
        filterGroups: filterGroups,
        groupByOptions: groupByOptions,
        client: clientprovider.client,
        session: clientprovider.currentsession,
        model: 'crm.lead',
        onApply: (values) {
          setState(() {
            filterMyActivities = values['status_my_activities'] ?? false;
            filterUnassigned = values['status_unassigned'] ?? false;
            filterLost = values['stages_lost'] ?? false;
            filterArchived = values['archived_archived'] ?? false;
            filterLateActivities =
                values['activity_category_late_activities'] ?? false;
            filterTodayActivities =
                values['activity_category_today_activities'] ?? false;
            filterFutureActivities =
                values['activity_category_future_activities'] ?? false;
            filterCurrentMonth = values[
                    'creation_date_${currentMonth.toLowerCase().replaceAll(' ', '_')}'] ??
                false;
            filterPreviousMonth = values[
                    'creation_date_${previousMonth.toLowerCase().replaceAll(' ', '_')}'] ??
                false;
            filterTwoMonthsAgo = values[
                    'creation_date_${twoMonthsAgo.toLowerCase().replaceAll(' ', '_')}'] ??
                false;
            filterCurrentMonthClose = values[
                    'closing_date_${currentMonth.toLowerCase().replaceAll(' ', '_')}'] ??
                false;
            filterPreviousMonthClose = values[
                    'closing_date_${previousMonth.toLowerCase().replaceAll(' ', '_')}'] ??
                false;
            filterTwoMonthsAgoClose = values[
                    'closing_date_${twoMonthsAgo.toLowerCase().replaceAll(' ', '_')}'] ??
                false;
            if (values['group_by_options_none'] == true) {
              leadProvider.setGroupBy(GroupByOption.none);
            } else if (values['group_by_options_stage'] == true) {
              leadProvider.setGroupBy(GroupByOption.stage);
            } else if (values['group_by_options_salesperson'] == true) {
              leadProvider.setGroupBy(GroupByOption.salesperson);
            } else if (values['group_by_options_sales_team'] == true) {
              leadProvider.setGroupBy(GroupByOption.team);
            } else if (values['group_by_options_country'] == true) {
              leadProvider.setGroupBy(GroupByOption.country);
            } else if (values['group_by_options_creation_date'] == true) {
              leadProvider.setGroupBy(GroupByOption.createDate);
            } else {
              bool anyGroupBySelected =
                  values['group_by_options_none'] == true ||
                      values['group_by_options_stage'] == true ||
                      values['group_by_options_salesperson'] == true ||
                      values['group_by_options_sales_team'] == true ||
                      values['group_by_options_country'] == true ||
                      values['group_by_options_creation_date'] == true;

              if (!anyGroupBySelected) {
                leadProvider.setGroupBy(GroupByOption.none);
              }
            }

            if (leadProvider.currentGroupBy != GroupByOption.none) {
              selectedTabIndex = 0;
            }

            hasLeadFilters =
                filterUnassigned || filterPartnerAssigned || filterMyActivities;
            hasStageFilters = filterLost;
            hasActivityCategoryFilters = filterLateActivities ||
                filterTodayActivities ||
                filterFutureActivities;
            hasCreationDateFilters =
                filterCurrentMonth || filterPreviousMonth || filterTwoMonthsAgo;
            hasClosingDateFilters = filterCurrentMonthClose ||
                filterPreviousMonthClose ||
                filterTwoMonthsAgoClose;
          });

          if (values.containsKey('custom_filters')) {
            final customFilterRules =
                values['custom_filters'] as Map<String, dynamic>;

            customFilters =
                _convertCustomFiltersToOdooDomain(customFilterRules);
            hasCustomFilters = customFilters.isNotEmpty;
          } else {
            customFilters = [];
            hasCustomFilters = false;
          }

          final leadDataProvider =
              Provider.of<LeadDataProvider>(context, listen: false);

          bool isFullClear = !filterMyActivities &&
              !filterUnassigned &&
              !filterLost &&
              !filterArchived &&
              !filterLateActivities &&
              !filterTodayActivities &&
              !filterFutureActivities &&
              !filterCurrentMonth &&
              !filterPreviousMonth &&
              !filterTwoMonthsAgo &&
              !filterCurrentMonthClose &&
              !filterPreviousMonthClose &&
              !filterTwoMonthsAgoClose &&
              !hasCustomFilters &&
              leadDataProvider.currentGroupBy == GroupByOption.none;

          final List<String> activeFilters = [];

          if (filterMyActivities) activeFilters.add("My Activities");
          if (filterUnassigned) activeFilters.add("Unassigned");
          if (filterLost) activeFilters.add("Lost");
          if (filterArchived) activeFilters.add("Archived");
          if (filterLateActivities) activeFilters.add("Late Activities");
          if (filterTodayActivities) activeFilters.add("Today Activities");
          if (filterFutureActivities) activeFilters.add("Future Activities");
          if (filterCurrentMonth) activeFilters.add("Created This Month");
          if (filterPreviousMonth) activeFilters.add("Created Last Month");
          if (filterTwoMonthsAgo) activeFilters.add("Created 2 Months Ago");
          if (filterCurrentMonthClose) activeFilters.add("Closing This Month");
          if (filterPreviousMonthClose) activeFilters.add("Closing Last Month");
          if (filterTwoMonthsAgoClose) {
            activeFilters.add("Closing 2 Months Ago");
          }

          if (hasCustomFilters && customFilters.isNotEmpty) {
            activeFilters.add("Custom (${customFilters.length})");
          }

          if (isFullClear) {
            leadDataProvider.clearFilters(reload: true, context: context);
          } else {
            leadDataProvider.selectedFilters = activeFilters;

            // New filters mean a new result set: start from its first page.
            _fetchLeads(resetPage: true);
          }
        },
      ),
    );
  }

  /// Converts custom filter rules into an Odoo-compatible domain list.
  ///
  /// Input example:
  /// {
  ///   "rule_1": { "field": "name", "operator": "contains", "value": "CRM" }
  /// }
  ///
  /// Output:
  /// [ ["name", "ilike", "CRM"] ]
  ///
  /// Returns:
  /// - A list of Odoo domain expressions used in RPC calls.
  List<dynamic> _convertCustomFiltersToOdooDomain(
      Map<String, dynamic> customFilterRules) {
    List<dynamic> domain = [];

    customFilterRules.forEach((key, ruleData) {
      if (ruleData is Map<String, dynamic>) {
        final field = ruleData['field'] as String?;
        final operator = ruleData['operator'] as String?;
        final value = ruleData['value'];

        if (field != null && operator != null && value != null) {
          String odooOperator = _convertOperatorToOdoo(operator);
          domain.add([field, odooOperator, value]);
        }
      }
    });

    return domain;
  }

  /// Maps UI filter operators to Odoo domain operators.
  ///
  /// Examples:
  /// - "equals"       → "="
  /// - "contains"     → "ilike"
  /// - "greater_than" → ">"
  /// - "is_set"       → "!="
  ///
  /// Falls back to the original operator if no mapping is found.
  String _convertOperatorToOdoo(String operator) {
    switch (operator) {
      case 'equals':
        return '=';
      case 'not_equals':
        return '!=';
      case 'contains':
        return 'ilike';
      case 'not_contains':
        return 'not ilike';
      case 'starts_with':
        return '=ilike';
      case 'ends_with':
        return '=ilike';
      case 'greater_than':
        return '>';
      case 'greater_equal':
        return '>=';
      case 'less_than':
        return '<';
      case 'less_equal':
        return '<=';
      case 'in':
        return 'in';
      case 'not_in':
        return 'not in';
      case 'is_set':
        return '!=';
      case 'is_not_set':
        return '=';
      default:
        return operator;
    }
  }

  /// Initializes the Leads screen.
  ///
  /// Behavior:
  /// - Loads initial leads when screen is opened
  /// - Subscribes to [CompanyRefreshBus] to reload leads when company changes
  @override
  void initState() {
    super.initState();
    final leadprovider = Provider.of<LeadDataProvider>(context, listen: false);
    leadprovider.canManageSkills();

    if (widget.isCustom) {
      if (leadprovider.leads.isEmpty) {
        leadprovider.initlead(context);
      }
    }
    _companySub = CompanyRefreshBus.stream.listen((_) async {
      if (!mounted) return;
      await context.read<CompanyProvider>().initialize();
      if (!mounted) return;
      // Another company's leads: its page 3 may not exist.
      _fetchLeads(resetPage: true);
    });
  }

  /// Debounce timer of the search box, cancelled on dispose and when filters are cleared.
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _companySub.cancel();
    super.dispose();
  }

  /// Index of the active view in [viewWidgets] and [items].
  int selectedTabIndex = 0;

  /// Position of the Graph view in [viewWidgets] and the view selector.
  static const int _graphTabIndex = 3;

  /// Refreshes the leads list using the currently active filters and search query.
  ///
  /// Used by:
  /// - Pull-to-refresh
  /// - View widgets (List, Kanban, Calendar, etc.)
  Future<void> _refreshLeads() => _fetchLeads();

  /// Fetches leads with everything the screen currently has applied: the
  /// search text, every filter and the custom filter domain.
  ///
  /// The single place those are gathered, so that search, paging, refresh and
  /// filter changes all ask the server the same question. Search and paging
  /// used to build their own argument lists and left out the custom filters
  /// (and, for search, the archived flag), so a result silently widened as soon
  /// as the user typed or turned a page.
  ///
  /// - [resetPage]: the query changed, start from the first page.
  /// - [page]: show this (0-based) page of the same query.
  /// - [loading]: show the skeleton instead of keeping the rows on screen.
  /// - [searchText]: overrides the search box, for a clear that races the
  ///   controller.
  Future<void> _fetchLeads({
    bool loading = true,
    bool resetPage = false,
    int? page,
    String? searchText,
  }) async {
    if (!mounted) return;
    final leadProvider = Provider.of<LeadDataProvider>(context, listen: false);
    await leadProvider.getLeads(
      context: context,
      loading: loading,
      resetPage: resetPage,
      page: page,
      searchText: searchText ?? leadProvider.searchController.text,
      unAssigned: filterUnassigned,
      partnerassigned: filterPartnerAssigned,
      myactivities: filterMyActivities,
      lost: filterLost,
      hasArchived: filterArchived,
      leadmonthNow: filterCurrentMonth,
      leadbeforeMonth: filterPreviousMonth,
      leadbeforetwoMonth: filterTwoMonthsAgo,
      leadmonthNowclose: filterCurrentMonthClose,
      leadbeforeMonthclose: filterPreviousMonthClose,
      leadbeforetwoMonthclose: filterTwoMonthsAgoClose,
      lateactivity: filterLateActivities,
      todayactivity: filterTodayActivities,
      futureactivity: filterFutureActivities,
      leaddatefilters: hasCreationDateFilters,
      leaddatefiltersclose: hasClosingDateFilters,
      leadfilter: hasLeadFilters,
      stagefilters: hasStageFilters,
      activitycatgoryfilter: hasActivityCategoryFilters,
      customFilter: hasCustomFilters ? customFilters : null,
    );
  }

  /// Returns the active view widget based on the selected tab index.
  ///
  /// Views:
  /// 0 → List or Grouped List (based on group-by)
  /// 1 → Kanban
  /// 2 → Calendar
  /// 3 → Graph
  /// 4 → Activity
  List<Widget> get viewWidgets {
    final leadProvider = Provider.of<LeadDataProvider>(context, listen: false);
    return [
      leadProvider.currentGroupBy != GroupByOption.none
          ? GroupedLeadListView(onRefresh: _refreshLeads)
          : LeadListView(onRefresh: _refreshLeads),
      LeadKanbanScreen(onRefresh: _refreshLeads),
      LeadsCalendar(onRefresh: _refreshLeads),
      LeadGraphWidget(onRefresh: _refreshLeads),
      LeadActivity(onRefresh: _refreshLeads),
    ];
  }

  /// Entries of the view selector (`icon`, `label` and an optional `assetUrl`), in the same order as [viewWidgets].
  List<Map<String, dynamic>> items = [
    {'icon': Icons.menu, 'label': 'List', 'assetUrl': 'assets/list.svg'},
    {
      'icon': Icons.view_kanban,
      'label': 'Kanban',
    },
    {
      // The calendar-with-dots glyph the activity icon uses on the cards.
      'icon': HugeIcons.strokeRoundedCalendar03,
      'label': 'Calendar',
    },
    {
      'icon': Icons.bar_chart,
      'label': 'Graph',
    },
    {
      'icon': Icons.access_time,
      'label': 'Activity',
    },
  ];

  /// Loads the current user's profile image from local storage.
  ///
  /// Reads:
  /// - userId from [SharedPreferences]
  /// - account data from [StorageService]
  ///
  /// Returns:
  /// - Base64 image string if available, otherwise null
  Future<String?> getCurrentUserImage() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getInt('userId') ?? 0;
    final storage = StorageService();
    final accounts = await storage.getAccounts();

    final currentUserId = userId;

    final currentAccount = accounts.firstWhere(
      (acc) => acc['userId'] == currentUserId,
      orElse: () => {},
    );

    return currentAccount['image'];
  }

  /// Whether the base64 payload [base64String] decodes to SVG markup rather than a raster image.
  bool isSvgBytes(String base64String) {
    final bytes = base64Decode(base64String);
    final content = String.fromCharCodes(bytes);
    return content.contains('<svg');
  }

  /// The row under the search bar on the Graph tab: the measure, the view
  /// selector and the line / bar switch. Paging and filter pills have no
  /// meaning for a chart of every lead.
  Widget _buildGraphToolbar(LeadDataProvider provider) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Flexible(child: _buildMeasureDropdown(provider)),
          const Spacer(),
          _buildViewSelector(provider),
          const SizedBox(width: 8),
          _buildGraphTypeToggles(provider),
        ],
      ),
    );
  }

  /// Builds the compact dropdown that switches between the List, Kanban, Calendar, Graph and Activity views.
  Widget _buildViewSelector(LeadDataProvider provider) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final selectedItem = items[selectedTabIndex];

    return Container(
      constraints: const BoxConstraints(minHeight: 35),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      margin: const EdgeInsets.only(right: 6),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[800] : Colors.grey[100],
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark ? Colors.grey[700]! : Colors.grey[300]!,
          width: 1,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton2<int>(
          value: selectedTabIndex,
          customButton: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selectedItem['icon'],
                size: 17,
                color: isDark ? Colors.white70 : Colors.black87,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  selectedItem['label'],
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    color: isDark ? Colors.white70 : Colors.black87,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.keyboard_arrow_down,
                size: 20,
                color: isDark ? Colors.white : Colors.black,
              ),
            ],
          ),

          onChanged: (index) {
            if (index != null) {
              setState(() {
                selectedTabIndex = index;
              });
            }
          },
          dropdownStyleData: DropdownStyleData(
            maxHeight: 250,
            width: 160,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isDark ? Colors.grey[700]! : Colors.grey[300]!,
              ),
              color: isDark ? Colors.grey[900] : Colors.white,
            ),
          ),
          items: items.asMap().entries.map((entry) {
            final isSelected = selectedTabIndex == entry.key;

            return DropdownMenuItem<int>(
              value: entry.key,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 6,
                  horizontal: 6,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? (isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.grey.withValues(alpha: 0.15))
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      entry.value['icon'],
                      size: 20,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      entry.value['label'],
                      style: TextStyle(
                        fontSize: 15,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  /// Builds the dropdown that picks the measure plotted by the graph view (for example Count or Expected Revenue) and applies it through [LeadDataProvider.applyFilter].
  Widget _buildMeasureDropdown(LeadDataProvider provider) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final filters = [
      "Count",
      "Days to Close",
      "Expected Revenue",
      "Expected MRR",
      "Probability",
      "Prorated MRR",
      "Prorated Recurring Revenue",
      "Prorated Revenue",
      "Recurring Revenue"
    ];

    return Container(
      width: 110,
      height: 40,
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[900] : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark ? Colors.grey[700]! : Colors.grey[300]!,
          width: 1,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton2<String>(
          isExpanded: true,
          value: provider.selectedFilterLead,
          onChanged: (value) {
            if (value != null) {
              provider.applyFilter(value);
            }
          },
          buttonStyleData: const ButtonStyleData(
            height: 40,
            padding: EdgeInsets.symmetric(horizontal: 8),
          ),
          iconStyleData: IconStyleData(
            icon: Icon(Icons.keyboard_arrow_down,
                size: 16, color: isDark ? Colors.white : Colors.black),
          ),
          dropdownStyleData: DropdownStyleData(
            maxHeight: 250,
            width: 160,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isDark ? Colors.grey[700]! : Colors.grey[300]!,
                width: 1,
              ),
              color: isDark ? Colors.grey[900] : Colors.white,
            ),
          ),
          items: filters.map((filter) {
            return DropdownMenuItem<String>(
              value: filter,
              child: Text(
                filter,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  /// Builds the pair of buttons that switch the graph between line and bar charts.
  Widget _buildGraphTypeToggles(LeadDataProvider provider) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildToggleIcon(
          icon: HugeIcons.strokeRoundedChartLineData03,
          selected: provider.graphViewIndex == 0,
          onTap: () => provider.setGraphViewIndex(0),
        ),
        const SizedBox(width: 6),
        _buildToggleIcon(
          icon: Icons.bar_chart,
          selected: provider.graphViewIndex == 1,
          onTap: () => provider.setGraphViewIndex(1),
        ),
      ],
    );
  }

  /// Builds one square toggle button showing [icon], highlighted when [selected].
  Widget _buildToggleIcon({
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? Colors.white : Colors.black)
              : isDark
                  ? Colors.grey[900]
                  : Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected
                ? (isDark ? Colors.white : Colors.black)
                : (isDark ? Colors.grey[700]! : Colors.grey[300]!),
          ),
        ),
        child: Icon(
          icon,
          size: 18,
          color: selected
              ? (isDark ? Colors.black : Colors.white)
              : (isDark ? Colors.white : Colors.black),
        ),
      ),
    );
  }

  /// Builds the main Leads UI.
  ///
  /// Layout:
  /// - AppBar with company selector & user avatar
  /// - Search bar with filter & view selector
  /// - Floating action button to create a new Lead
  /// - Active view widget (List / Kanban / Calendar / Graph / Activity)
  @override
  Widget build(BuildContext context) {
    return Consumer3<LeadDataProvider, OdooClientManager, LeadFormProvider>(
        builder: (context, provider, clientprovider, leadformprovider, child) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      return Scaffold(
        floatingActionButton: FloatingActionButton(
          backgroundColor: AppTheme.primaryColor,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          onPressed: () async {
            bool cleared = leadformprovider.clearAll('lead');

            if (cleared) {
              Navigator.push(
                context,
                SlidingPageTransitionRL(
                    page: NewLeadForm(
                  lead: {},
                  isNew: true,
                  type: 'lead',
                )),
              ).then((result) {
                if (result == true && mounted) {
                  _refreshLeads();
                }
              });
            }
          },
          child: const Icon(
            Icons.add,
            color: Colors.white,
            size: 28,
          ),
        ),
        backgroundColor:
            isDark ? const Color(0xFF212121) : const Color(0xFFFAFAFA),
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor:
              isDark ? const Color(0xFF212121) : const Color(0xFFFAFAFA),
          elevation: 0,
          title: Text(
            'Leads',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 22,
              color: isDark ? Colors.white : Colors.black,
            ),
          ),
          actions: [
            CompanySelectorWidget(
              onCompanyChanged: () async {
                if (!mounted) return;
                final provider = context.read<CompanyProvider>();
                final companyName =
                    provider.selectedCompany?['name']?.toString() ?? 'company';
                CompanyRefreshBus.notify();

                CustomSnackbar.showSuccess(context, 'Switched to $companyName');
              },
            ),
            SizedBox(
              width: 10,
            ),
            Consumer<OdooClientManager>(
              builder: (context, provider, child) {
                final imageBase64 = provider.currentUserImage;

                return GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ConfigurationScreen(),
                      ),
                    ).then((_) async {
                      if (!mounted) return;
                      await provider.updateUserImage();
                      // Switching account there replaces the whole stack, so
                      // this screen can be gone once the image has loaded.
                      if (!mounted) return;
                      setState(() {});
                    });
                  },
                  child: CircleAvatar(
                    radius: 18,
                    backgroundColor: Colors.grey.shade200,
                    backgroundImage:
                        (imageBase64 != null && !isSvgBytes(imageBase64))
                            ? MemoryImage(base64Decode(imageBase64))
                            : null,
                    child: imageBase64 == null
                        ? const Icon(
                            HugeIcons.strokeRoundedUserCircle,
                            size: 20,
                            color: Colors.black,
                          )
                        : isSvgBytes(imageBase64)
                            ? ClipOval(
                                child: SvgPicture.memory(
                                  base64Decode(imageBase64),
                                  width: 36,
                                  height: 36,
                                  fit: BoxFit.cover,
                                ),
                              )
                            : null,
                  ),
                );
              },
            ),
            SizedBox(
              width: 12,
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(
                top: 0.0,
                left: 16.0,
                right: 16.0,
                bottom: 8.0,
              ),
              child: CustomSearchTextField(
                controller: provider.searchController,
                readOnly: provider.isLoading,
                hintText: 'Search by lead name or customer',
                onFilterTap: () =>
                    showFilterBottomSheet(context, clientprovider),
                onChanged: (query) {
                  // Flags the list as busy on the keystroke itself, so the
                  // debounce window shows the skeleton instead of an empty
                  // list that reads as "nothing found".
                  provider.markSearchPending();
                  _debounce?.cancel();

                  // A new search starts from page 1: from page 3 its few
                  // results would sit at an offset that is past their end.
                  // Only the text is trimmed, so "  " counts as cleared.
                  if (query.trim().isNotEmpty) {
                    _debounce = Timer(const Duration(milliseconds: 300), () {
                      _fetchLeads(
                        loading: false,
                        resetPage: true,
                        searchText: provider.searchController.text.trim(),
                      );
                    });
                  } else {
                    _fetchLeads(
                      loading: false,
                      resetPage: true,
                      searchText: '',
                    );
                  }
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(
                top: 8.0,
                left: 16.0,
                right: 16.0,
                bottom: 16.0,
              ),
              child: selectedTabIndex == _graphTabIndex
                  ? _buildGraphToolbar(provider)
                  : _buildTopPaginationBar(provider, clientprovider),
            ),
            Expanded(
              child: viewWidgets[selectedTabIndex],
            ),
          ],
        ),
      );
    });
  }

  /// Display name of the active group-by field, or null when the list isn't
  /// grouped.
  String? _groupByLabel(GroupByOption groupBy) {
    if (groupBy == GroupByOption.none) return null;
    const displayNames = {
      'stage': 'Stage',
      'salesperson': 'Salesperson',
      'team': 'Team',
      'priority': 'Priority',
      'partner': 'Customer',
      'country': 'Country',
      'createDate': 'Creation Date',
      'expectedRevenue': 'Expected Revenue',
      'probability': 'Probability',
    };
    final name = groupBy.name;
    return displayNames[name] ?? name[0].toUpperCase() + name.substring(1);
  }

  /// Builds the bar above the list with the active filter pills, the view selector and the pagination controls.
  Widget _buildTopPaginationBar(
      LeadDataProvider provider, OdooClientManager odooInitProvider) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: FilterStatusPills(
              filterCount: provider.selectedFilters.length,
              groupByLabel: _groupByLabel(provider.currentGroupBy),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildViewSelector(provider),
              PaginationControls(
                rangeText:
                    "${provider.startRecord}-${provider.endRecord} / ${provider.pagerTotal}",
                totalCount: provider.pagerTotal,
                hasPrevious: provider.hasPreviousPage,
                hasNext: provider.hasNextPage,
                onPrevious: () => _goToPreviousPage(provider, odooInitProvider),
                onNext: () => _goToNextPage(provider, odooInitProvider),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Navigates to the previous page of leads.
  void _goToPreviousPage(
      LeadDataProvider provider, OdooClientManager odooInitProvider) {
    _changePage(provider, -1);
  }

  /// Navigates to the next page of leads.
  void _goToNextPage(
      LeadDataProvider provider, OdooClientManager odooInitProvider) {
    _changePage(provider, 1);
  }

  /// Moves [delta] pages. A grouped list already holds every group, so it only
  /// changes the groups shown; a flat list fetches that page through
  /// [_fetchLeads], so the page keeps the filters, archived flag and custom
  /// filters of page 1 (the provider's own `goToNextPage` was handed only the
  /// search text and fetched later pages unfiltered).
  void _changePage(LeadDataProvider provider, int delta) {
    if (provider.isLoading) return;
    final int target = provider.currentPage + delta;
    if (target < 0 || target >= provider.totalPages) return;

    if (provider.isGrouped) {
      provider.showGroupPage(target);
    } else {
      _fetchLeads(page: target);
    }
  }
}
