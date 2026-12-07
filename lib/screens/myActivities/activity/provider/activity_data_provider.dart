import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:mobo_crm/global_methods/widgets/custom_filters.dart';
import 'package:mobo_crm/initilisation.dart';
import 'package:mobo_crm/models/models.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/company/session/company_session_manager.dart';

/// Provider for managing activity-related data and filters in CRM.
///
/// Responsibilities:
/// - Fetch activity data from Odoo using dynamic filters.
/// - Maintain a graph-friendly dataset for visualization.
/// - Handle search, stage, and date filters.
/// - Provide color coding for activity states.
class ActivityDataProvider extends ChangeNotifier {
  /// Whether [getActivityData] is loading a page of records.
  bool isLoading = false;
  /// The `crm.lead` records of the current page that have activities, with Odoo `false` values mapped to null.
  List<Map<dynamic, dynamic>> activityData = [];
  /// Names of all `mail.activity.type` records, used by the calendar and schedule views.
  List<String> activityNames = [];
  /// Colours used for the `overdue`, `today` and `planned` activity states.
  final Map<String, Color> activityStateColors = {
    "overdue": Colors.red,
    "today": Colors.orange,
    "planned": const Color(0xFF43B75D),
  };
  /// Whether the current user belongs to `base.group_system`; set by [canManageSkills].
  bool isAdmin = false;
  /// Index into [viewItems] of the view being shown; 1 (kanban) by default.
  int selectedViewIndex = 1;

  /// Zero-based index of the page currently loaded.
  int _currentPage = 0;
  /// Page size used for `search_read` and for the page arithmetic.
  final int _limit = 40;
  /// Total number of records matching the current filters (`search_count`).
  int _totalCount = 0;
  /// Whether more records exist beyond the current page.
  bool _hasMoreData = false;

  /// Zero-based index of the page currently loaded.
  int get currentPage => _currentPage;
  /// Number of records fetched per page.
  int get limit => _limit;
  /// Total number of records matching the current filters.
  int get totalCount => _totalCount;
  /// Whether more records exist beyond the current page.
  bool get hasMoreData => _hasMoreData;

  /// Whether a page before the current one exists.
  bool get hasPreviousPage => _currentPage > 0;
  /// Whether a page after the current one exists.
  bool get hasNextPage => (_currentPage + 1) * _limit < _totalCount;

  /// Number of pages needed for [totalCount] records at [limit] per page.
  int get totalPages => (_totalCount / _limit).ceil();

  /// One-based index of the first record on the current page, or 0 when there are none.
  int get startRecord => _totalCount == 0 ? 0 : (_currentPage * _limit) + 1;

  /// One-based index of the last record on the current page, or 0 when there are none.
  int get endRecord {
    if (_totalCount == 0) return 0;
    return ((_currentPage + 1) * _limit > _totalCount
        ? _totalCount
        : (_currentPage + 1) * _limit);
  }

  /// Entries of the view-selector dropdown (`icon` and `label`); the order matches `MyActivitesMainScreen`'s view widgets.
  List<Map<String, dynamic>> viewItems = [
    {
      'icon': Icons.vertical_distribute_rounded,
      'label': 'List',
    },
    {
      'icon': Icons.view_kanban,
      'label': 'Kanban',
    },
    {
      'icon': Icons.bar_chart,
      'label': 'Graph',
    },
    {
      'icon': HugeIcons.strokeRoundedCalendar03,
      'label': 'Calendar',
    },
    {
      'icon': Icons.access_time,
      'label': 'Schedule',
    },
  ];

  /// Switches to the view at [index] in [viewItems] and notifies listeners.
  void updateViewIndex(int index) {
    selectedViewIndex = index;
    notifyListeners();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  /// Parses the major version number from a server version string.
  int parseMajorVersion(String serverVersion) {
    final match = RegExp(r'\d+').firstMatch(serverVersion);
    if (match != null) {
      return int.tryParse(match.group(0)!) ?? 0;
    }
    return 0;
  }

  /// Checks whether the current user belongs to `base.group_system` and stores it in [isAdmin].
  ///
  /// A failed lookup leaves the flag unchanged.
  Future<void> canManageSkills() async {
    final prefs = await SharedPreferences.getInstance();
    final int userId = prefs.getInt('userId') ?? 0;
    final int majorVersion = prefs.getInt('version') ?? 0;

    // has_group(self, group_ext_id)'s call signature differs by Odoo major
    // version: 17 and earlier take just the group's external id (the
    // dispatcher forwards it onto an unbrowsed `res.users` recordset,
    // which falls back to the session's own uid); 18+ expect the user id
    // leading the args instead, since their dispatcher browses args[0] as
    // the id before calling the method. Sending the wrong shape throws a
    // TypeError server-side before has_group ever runs.
    Future<bool> hasGroup(String groupExtId) async {
      return await CompanySessionManager.callKwWithCompany({
            'model': 'res.users',
            'method': 'has_group',
            'args': majorVersion >= 18
                ? [userId, groupExtId]
                : [groupExtId],
            'kwargs': {},
          }) ==
          true;
    }

    final bool admin;
    try {
      admin = await hasGroup('base.group_system');
    } catch (_) {
      // A failed lookup (e.g. expired session) isn't a "no"; keep the flag.
      return;
    }

    isAdmin = admin;
    notifyListeners();
  }

  /// Deletes the `crm.lead` with [id] from the server and removes it from [activityData].
  ///
  /// Errors are swallowed and leave the list unchanged.
  Future<void> deleteLead(int id) async {
    try {
      await CompanySessionManager.callKwWithCompany({
        'model': 'crm.lead',
        'method': 'unlink',
        'args': [
          [id]
        ],
        'kwargs': {},
      });

      activityData.removeWhere((lead) => lead['id'] == id);

      notifyListeners();
    } catch (_) {}
  }

  /// Name of the measure plotted in the graph (for example `Count` or `Expected Revenue`).
  String selectedFilter = "Count";
  /// Selected chart type of the graph view: 0 line, 1 bar.
  int selectedIndexActivity = 0;
  /// Per-stage totals of the loaded leads, one map per stage, plotted by the graph view.
  List<Map<String, dynamic>> activityGraphData = [];
  /// Controller of the search field above the views.
  TextEditingController searchController = TextEditingController();

  /// Fetches activity data from Odoo and processes it for display.
  ///
  /// Supports a wide variety of filters:
  /// - Date filters (current month, past months)
  /// - Stage filters (lost, won, ongoing)
  /// - Activity filters (late, today, future, category)
  /// - Search text
  ///
  /// Populates both `activityData` and `activityGraphData` for visualization.
  Future<void> getActivityData({
    BuildContext? context,
    bool dateFiltersClose = false,
    bool filter = true,
    bool dateFilters = false,
    bool stageFilters = false,
    bool unAssigned = false,
    bool partnerAssigned = false,
    bool myActivities = true,
    bool lost = false,
    bool monthNow = false,
    bool beforeMonth = false,
    bool beforeTwoMonth = false,
    bool beforeMonthClose = false,
    bool beforeTwoMonthClose = false,
    bool monthNowClose = false,
    bool lateActivity = false,
    bool todayActivity = false,
    bool futureActivity = false,
    bool activityCategoryFilter = false,
    String searchText = "",
    bool resetPagination = true,
  }) async {
    isLoading = true;
    final clientProvider =
        Provider.of<OdooClientManager>(context!, listen: false);

    if (resetPagination) {
      _currentPage = 0;
    }

    activityData.clear();
    activityGraphData.clear();

    List<dynamic> filters = [];
    if (myActivities) {
      filters.add(
          ['activity_user_id', '=', clientProvider.currentsession!.userId]);
    } else {
      filters.add(['activity_user_id', '!=', false]);
    }

    List<dynamic> dataFilterList = CustomFilters().getLeadDataFilter(
      leadfilter: filter,
      myactivities: false,
      unAssigned: unAssigned,
      partnerassigned: partnerAssigned,
    );
    filters = [...filters, ...dataFilterList];

    List<dynamic> stageFiltersList = CustomFilters().getStageFilters(
      stagefilters: stageFilters,
      lost: lost,
      won: false,
      onGoing: false,
    );

    filters = [...filters, ...stageFiltersList];

    List<dynamic> allDateFilterList = CustomFilters().getLeadDateFilters(
      leaddatefilters: dateFilters,
      leadmonthNow: monthNow,
      leadbeforeMonth: beforeMonth,
      leadbeforetwoMonth: beforeTwoMonth,
    );

    List<dynamic> allDateFilterListClose =
        CustomFilters().getLeadDateFiltersClose(
      leaddatefiltersclose: dateFiltersClose,
      leadmonthNowclose: monthNowClose,
      leadbeforeMonthclose: beforeMonthClose,
      leadbeforetwoMonthclose: beforeTwoMonthClose,
    );

    List<dynamic> mergeDateFilters = CustomFilters().mergeDateFilters(
      leadDateFilterExpected: [],
      leaddatefilterExpected: false,
      leaddatefilters: dateFilters,
      leaddatefiltersclose: dateFiltersClose,
      leadDateFilters: allDateFilterList,
      leadDateFiltersClose: allDateFilterListClose,
    );

    filters = [...filters, ...mergeDateFilters];

    List activityFilter = CustomFilters().getActivityFilters(
      activitycatgoryfilter: activityCategoryFilter,
      lateactivity: lateActivity,
      todayactivity: todayActivity,
      futureactivity: futureActivity,
    );

    filters = [...filters, ...activityFilter];

    if (searchText.isNotEmpty) {
      filters.add('|');
      filters.add(['name', 'ilike', '%$searchText']);
      filters.add(['team_id', 'ilike', '%$searchText']);
    }

    final prefs = await SharedPreferences.getInstance();
    final int version = prefs.getInt('version') ?? 0;

    try {
      final countResponse = await CompanySessionManager.callKwWithCompany({
        'model': 'crm.lead',
        'method': 'search_count',
        'args': [filters],
        'kwargs': {},
      });

      _totalCount = countResponse as int? ?? 0;
      _hasMoreData = (_currentPage + 1) * _limit < _totalCount;

      final detailsRaw = await CompanySessionManager.callKwWithCompany({
        'model': 'crm.lead',
        'method': 'search_read',
        'args': [filters],
        'kwargs': {
          'limit': _limit,
          'offset': _currentPage * _limit,
          'fields': [
            'name',
            'create_date',
            'stage_id',
            'email_from',
            'city',
            'type',
            'country_id',
            'team_id',
            'user_id',
            'activity_date_deadline',
            'activity_ids',
            'activity_type_id',
            'activity_state',
            'activity_user_id',
            'probability',
            'partner_id',
            'company_currency',
            'expected_revenue',
            'partner_name',
            'street',
            'contact_name',
            'email_cc',
            'function',
            'phone',
            'mobile',
            'priority',
            'tag_ids',
            'campaign_id',
            'medium_id',
            'source_id',
            'referred',
            'date_open',
            'date_closed',
            'message_bounce',
            'description',
            // Computed per lead; 19 fails the whole read for restricted users.
            if (version < 19) 'duplicate_lead_ids',
            'active',
            'activity_user_id',
            'day_close',
            'recurring_revenue_monthly',
            'recurring_revenue_monthly_prorated',
            'recurring_revenue_prorated',
            'prorated_revenue',
            'recurring_revenue',
          ],
        },
      });

      final activityResponse = await CompanySessionManager.callKwWithCompany({
        'model': 'mail.activity.type',
        'method': 'search_read',
        'args': [],
        'kwargs': {
          'fields': ['name']
        }
      });

      if (activityResponse is List) {
        activityNames = activityResponse
            .whereType<Map<String, dynamic>>()
            .map((activity) => activity['name'].toString())
            .toList();
      }

      if (detailsRaw != null && detailsRaw is List) {
        final details = detailsRaw.map((lead) {
          return lead.map(
              (key, value) => MapEntry(key, value == false ? null : value));
        }).toList();

        if (details.isNotEmpty) {
          List<Map<dynamic, dynamic>> updatedDetails = [];

          for (var detail in details) {
            detail['user_image'] = null;
            updatedDetails.add(detail);
          }

          activityData = updatedDetails;

          List<LeadCrmModel> leads = detailsRaw.map<LeadCrmModel>((lead) {
            return LeadCrmModel.fromJson(Map<String, dynamic>.from(lead));
          }).toList();

          Map<String, int> stageCounts = {};
          Map<String, num> stageDayCloseTotal = {};
          Map<String, num> stageExpectedRevenue = {};
          Map<String, num> stageRecurringRevenueMonthly = {};
          Map<String, num> stageProbability = {};
          Map<String, num> stageRecurringRevenueMonthlyProrated = {};
          Map<String, num> stageRecurringRevenueProrated = {};
          Map<String, num> stageProratedRevenue = {};
          Map<String, num> stageRecurringRevenue = {};

          for (var lead in leads) {
            String stageName = lead.stageName;

            stageCounts[stageName] = (stageCounts[stageName] ?? 0) + 1;

            stageDayCloseTotal[stageName] =
                (stageDayCloseTotal[stageName] ?? 0) + lead.dayClose;
            stageExpectedRevenue[stageName] =
                (stageExpectedRevenue[stageName] ?? 0) + lead.expectedRevenue;
            stageRecurringRevenueMonthly[stageName] =
                (stageRecurringRevenueMonthly[stageName] ?? 0) +
                    lead.recurringRevenueMonthly;
            stageProbability[stageName] =
                (stageProbability[stageName] ?? 0) + lead.probability;
            stageRecurringRevenueMonthlyProrated[stageName] =
                (stageRecurringRevenueMonthlyProrated[stageName] ?? 0) +
                    lead.recurringRevenueMonthlyProrated;
            stageRecurringRevenueProrated[stageName] =
                (stageRecurringRevenueProrated[stageName] ?? 0) +
                    lead.recurringRevenueProrated;
            stageProratedRevenue[stageName] =
                (stageProratedRevenue[stageName] ?? 0) + lead.proratedRevenue;
            stageRecurringRevenue[stageName] =
                (stageRecurringRevenue[stageName] ?? 0) + lead.recurringRevenue;
          }

          activityGraphData = stageCounts.entries.map((e) {
            return {
              'stage': e.key,
              'count': e.value,
              'total_day_close': stageDayCloseTotal[e.key] ?? 0,
              'total_expected_revenue': stageExpectedRevenue[e.key] ?? 0,
              'recurring_revenue_monthly':
                  stageRecurringRevenueMonthly[e.key] ?? 0,
              'probability': stageProbability[e.key] ?? 0,
              'recurring_revenue_monthly_prorated':
                  stageRecurringRevenueMonthlyProrated[e.key] ?? 0,
              'recurring_revenue_prorated':
                  stageRecurringRevenueProrated[e.key] ?? 0,
              'prorated_revenue': stageProratedRevenue[e.key] ?? 0,
              'recurring_revenue': stageRecurringRevenue[e.key] ?? 0,
            };
          }).toList();

          isLoading = false;
          notifyListeners();
        } else {
          isLoading = false;
          notifyListeners();
        }
      }
    } catch (e) {
      isLoading = false;
      notifyListeners();
    }
  }

  /// Applies a filter to the activity graph.
  void applyFilter(String filter) {
    selectedFilter = filter;
    updateStageData();
    notifyListeners();
  }

  /// Updates stage data ordering based on the selected filter.
  ///
  /// Supported filters: Count, Days to Close, Expected Revenue, Expected MRR,
  /// Probability, Prorated MRR, Prorated Recurring Revenue, Prorated Revenue, Recurring Revenue
  void updateStageData() {
    Map<String, String> filterKeyMap = {
      'Count': "count",
      'Days to Close': 'total_day_close',
      'Expected Revenue': 'total_expected_revenue',
      'Expected MRR': 'recurring_revenue_monthly',
      'Probability': 'probability',
      'Prorated MRR': 'recurring_revenue_monthly_prorated',
      'Prorated Recurring Revenue': 'recurring_revenue_prorated',
      'Prorated Revenue': 'prorated_revenue',
      'Recurring Revenue': 'recurring_revenue',
    };

    String dataKey = filterKeyMap[selectedFilter] ?? '';

    List<Map<String, dynamic>> stageDataToSort;
    stageDataToSort = activityGraphData;
    if (dataKey.isNotEmpty) {
      stageDataToSort.sort((a, b) {
        var valueA = a[dataKey] ?? 0;
        var valueB = b[dataKey] ?? 0;
        return valueA.compareTo(valueB);
      });
    }
  }

  /// Loads the next page with the given filters; does nothing on the last page or while loading.
  Future<void> goToNextPage({
    required BuildContext context,
    bool myActivities = true,
    bool monthNowClose = false,
    bool beforeMonthClose = false,
    bool beforeTwoMonthClose = false,
    bool monthNow = false,
    bool beforeMonth = false,
    bool beforeTwoMonth = false,
    bool dateFilters = false,
    bool dateFiltersClose = false,
    bool lateActivity = false,
    bool todayActivity = false,
    bool futureActivity = false,
    bool unAssigned = false,
    bool partnerAssigned = false,
    bool stageFilters = false,
    bool lost = false,
    bool activityCategoryFilter = false,
  }) async {
    if (!hasNextPage || isLoading) return;

    _currentPage++;
    await getActivityData(
      context: context,
      searchText: searchController.text,
      myActivities: myActivities,
      monthNowClose: monthNowClose,
      beforeMonthClose: beforeMonthClose,
      beforeTwoMonthClose: beforeTwoMonthClose,
      monthNow: monthNow,
      beforeMonth: beforeMonth,
      beforeTwoMonth: beforeTwoMonth,
      dateFilters: dateFilters,
      dateFiltersClose: dateFiltersClose,
      lateActivity: lateActivity,
      todayActivity: todayActivity,
      futureActivity: futureActivity,
      unAssigned: unAssigned,
      partnerAssigned: partnerAssigned,
      stageFilters: stageFilters,
      lost: lost,
      activityCategoryFilter: activityCategoryFilter,
      resetPagination: false,
    );
  }

  /// Loads the previous page with the given filters; does nothing on the first page or while loading.
  Future<void> goToPreviousPage({
    required BuildContext context,
    bool myActivities = true,
    bool monthNowClose = false,
    bool beforeMonthClose = false,
    bool beforeTwoMonthClose = false,
    bool monthNow = false,
    bool beforeMonth = false,
    bool beforeTwoMonth = false,
    bool dateFilters = false,
    bool dateFiltersClose = false,
    bool lateActivity = false,
    bool todayActivity = false,
    bool futureActivity = false,
    bool unAssigned = false,
    bool partnerAssigned = false,
    bool stageFilters = false,
    bool lost = false,
    bool activityCategoryFilter = false,
  }) async {
    if (!hasPreviousPage || isLoading) return;

    _currentPage--;
    await getActivityData(
      context: context,
      searchText: searchController.text,
      myActivities: myActivities,
      monthNowClose: monthNowClose,
      beforeMonthClose: beforeMonthClose,
      beforeTwoMonthClose: beforeTwoMonthClose,
      monthNow: monthNow,
      beforeMonth: beforeMonth,
      beforeTwoMonth: beforeTwoMonth,
      dateFilters: dateFilters,
      dateFiltersClose: dateFiltersClose,
      lateActivity: lateActivity,
      todayActivity: todayActivity,
      futureActivity: futureActivity,
      unAssigned: unAssigned,
      partnerAssigned: partnerAssigned,
      stageFilters: stageFilters,
      lost: lost,
      activityCategoryFilter: activityCategoryFilter,
      resetPagination: false,
    );
  }
}
