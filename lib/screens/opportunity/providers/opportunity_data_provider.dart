import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:mobo_crm/global_methods/services/isar_caching_service.dart';
import 'package:mobo_crm/global_methods/widgets/custom_filters.dart';
import 'package:mobo_crm/global_methods/widgets/group_by_dropdown.dart';
import 'package:mobo_crm/initilisation.dart';
import 'package:mobo_crm/models/models.dart';
import 'package:mobo_crm/global_methods/services/global_error_handler.dart';
import 'package:mobo_crm/screens/opportunity/isar/opportunity_model_isar_cache.dart';
import 'package:mobo_crm/screens/opportunity/isar/opportunity_model_isar_graph.dart';
import 'package:odoo_rpc/odoo_rpc.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/company/services/company_session_service.dart';
import '../../../core/company/session/company_session_manager.dart';
import '../../../services/app_install_check.dart';
import '../../../utils/snackbar.dart';

/// A provider class that manages opportunity data in the CRM system.
///
/// Handles fetching opportunities from Odoo, caching with Isar, filtering,
/// grouping, pagination, and updating stages. Also provides utilities to
/// calculate aggregated metrics like total revenue or probability.
class OpportunityDataProvider extends ChangeNotifier {
  /// Session service used for company-scoped writes (stage and activity updates).
  final CompanySessionService sessionService;

  OpportunityDataProvider({required this.sessionService});

  /// The `crm.lead` opportunities currently loaded for the active filters and page, with Odoo `false` values mapped to null.
  List<Map<dynamic, dynamic>> opportunities = [];

  /// Id of the newest [getOpportunities] request; see the guard there.
  int _fetchSeq = 0;
  /// Cleared by [resetAllFilters]; not read elsewhere.
  bool isSearching = false;
  /// Whether a fetch that asked for a loading state is in progress; see [isBusy] for what lists should check.
  bool isLoading = false;

  /// Backing field of [isSearchPending].
  bool _isSearchPending = false;

  /// True from the keystroke that starts a search until the matching fetch
  /// finishes — covering both the debounce and the request itself.
  ///
  /// Search deliberately runs without a loading state so the search field
  /// stays usable while typing, which left [isLoading] false for that whole
  /// window. The list read "not loading + no rows" and rendered its "nothing
  /// found" placeholder over data that simply had not come back yet.
  bool get isSearchPending => _isSearchPending;

  /// What a list should treat as "still working": a fetch that asked for a
  /// loading state, or a search that has not landed yet.
  bool get isBusy => isLoading || _isSearchPending;

  /// Called from the search field on every keystroke, before the debounce, so
  /// the list switches to its skeleton immediately instead of after the wait.
  void markSearchPending() {
    if (_isSearchPending) return;
    _isSearchPending = true;
    notifyListeners();
  }

  /// Whether data was loaded from the Isar cache; not read elsewhere.
  bool isIsarDataLoaded = false;
  /// Structured error of the last failed fetch when no cached data was available, or null.
  AppError? catchError;
  /// Whether the last fetch failed and nothing could be shown; set a short delay after the failure.
  bool hasError = false;
  /// Controller of the search field above the opportunity views.
  TextEditingController searchController = TextEditingController();
  /// Index into [viewItems] of the view being shown.
  int selectedViewIndex = 0;

  /// Entries of the view selector (`icon` and `label`); the order matches the view widgets of `OpportunityMainScreen`.
  List<Map<String, dynamic>> viewItems = [
    {
      'icon': Icons.view_kanban,
      'label': 'Kanban',
    },
    {
      'icon': Icons.menu,
      'label': 'List',
    },
    {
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

  /// Switches to the view at [index] in [viewItems] and notifies listeners.
  void updateViewIndex(int index) {
    selectedViewIndex = index;
    notifyListeners();
  }

  /// Per-stage totals of the loaded opportunities, one map per stage, plotted by the pipeline graph.
  List<Map<String, dynamic>> _stageOpportunityData = [];

  /// The per-stage totals used by the pipeline graph; filled from the server or from the Isar cache.
  List<Map<String, dynamic>>? get stageOpportunityData => _stageOpportunityData;

  /// Cleared by [resetAllFilters]; not read elsewhere.
  List<Map<String, dynamic>> selectedCRMTags = [];
  /// Cleared by [resetAllFilters]; not read elsewhere.
  int? selectedPriority;
  /// Selected chart type of the pipeline graph (0 or 1), changed through [pipelineIndexChange].
  int selectedindexpipeline = 0;
  /// Page size used for `search_read` and for the page arithmetic.
  final int limit = 40;
  /// Not updated by the current fetch logic; pagination relies on [hasNextPage].
  bool hasMoreData = true;
  /// Zero-based record offset of the current page.
  int offset = 0;
  /// Zero-based index of the current page.
  int _currentPage = 0;
  /// Total number of records matching the current filters (`search_count`).
  int _totalCount = 0;
  /// The full Odoo domain of the last [getOpportunities] call, re-run by [refreshOpportunities].
  List lastFilter = [];
  /// Names of all `mail.activity.type` records, used by the activity and calendar views.
  List<String> activityNames = [];
  /// The `crm.stage` records (`id`, `name`, `sequence`) in sequence order; also saved in preferences for offline use.
  List<Map<String, dynamic>> crmStages = [];
  /// Backing field of [selectedFilters]; replaced rather than mutated.
  List<String> _selectedFilters = [];

  /// Labels of the filters selected in the filter sheet, such as `Pipeline`.
  List<String> get selectedFilters => _selectedFilters;
  /// Cleared by [resetAllFilters]; the screen keeps its own copy of this flag.
  bool filterWon = false;
  /// Cleared by [resetAllFilters]; the screen keeps its own copy of this flag.
  bool filterLost = false;
  /// Cleared by [resetAllFilters]; the screen keeps its own copy of this flag.
  bool filterOngoing = false;
  /// Cleared by [resetAllFilters]; the screen keeps its own copy of this flag.
  bool filterCurrentMonth = false;

  /// Whether the current user belongs to `base.group_system`; set by [canManageSkills].
  bool isAdmin = false;

  /// Resets all filters and search inputs.
  void resetAllFilters() {
    filterWon = false;
    filterLost = false;
    filterOngoing = false;
    filterCurrentMonth = false;

    _selectedFilters = [];
    selectedCRMTags.clear();
    selectedPriority = null;
    _currentGroupBy = GroupByOption.none;
    searchController.clear();
    isSearching = false;
    resetPagination();

    notifyListeners();
  }

  /// Updates selected filters and resets pagination.
  void setSelectedFilters(List<String> filters) {
    _selectedFilters = List.unmodifiable(filters);
    resetPagination();
    notifyListeners();
  }

  /// Clears filters, optionally reloads opportunities.
  void clearFilters({bool reload = true, BuildContext? context}) async {
    resetAllFilters();

    if (reload && context != null) {
      isLoading = true;
      notifyListeners();
      await getOpportunities(
        context: context,
        isOpportunity: true,
        isLead: false,
        loading: true,
      );
    }
  }

  /// Maps technical group names to enum values.
  static const Map<String, GroupByOption> groupTechnicalNames = {
    'Stage': GroupByOption.stage,
    'Salesperson': GroupByOption.salesperson,
    'Team': GroupByOption.team,
    'Priority': GroupByOption.priority,
    'Customer': GroupByOption.partner,
    'Country': GroupByOption.country,
    'Creation Date': GroupByOption.createDate,
    'Expected Revenue': GroupByOption.expectedRevenue,
    'Probability': GroupByOption.probability,
  };

  /// Maps activity states to UI colors.
  final Map<String, Color> activityStateColors = {
    "overdue": Colors.red,
    "today": Colors.orange,
    "planned": const Color(0xFF43B75D),
  };

  /// Currency symbol by `res.partner` id for the loaded opportunities; filled only when the `sale` module is installed.
  Map<int, String> partnerCurrencySymbolMap = {};

  /// Read access to [partnerCurrencySymbolMap], used to show revenue in the customer's currency.
  Map<int, String> get partnerSymbolMap => partnerCurrencySymbolMap;

  /// Backing field of [currentGroupBy].
  GroupByOption _currentGroupBy = GroupByOption.none;
  /// Backing field of [groupedOpportunities]; keys are group labels, sorted alphabetically.
  Map<String, List<Map<dynamic, dynamic>>> _groupedOpportunities = {};
  /// Whether each group, by label, is expanded; groups are expanded unless toggled.
  final Map<String, bool> _groupExpansionState = {};

  /// The active group-by option, [GroupByOption.none] when the list is flat.
  GroupByOption get currentGroupBy => _currentGroupBy;

  /// The loaded [opportunities] split by [currentGroupBy]; empty when not grouped.
  Map<String, List<Map<dynamic, dynamic>>> get groupedOpportunities =>
      _groupedOpportunities;

  /// Expanded state per group label, changed by [toggleGroupExpansion].
  Map<String, bool> get groupExpansionState => _groupExpansionState;

  /// Zero-based index of the current page.
  int get currentPage => _currentPage;

  /// Total number of records matching the current filters.
  int get totalCount => _totalCount;

  /// Whether a page before the current one exists.
  bool get hasPreviousPage => _currentPage > 0;

  /// Whether a page after the current one exists; always false while grouped, because grouped lists load every record.
  bool get hasNextPage {
    if (_currentGroupBy != GroupByOption.none) {
      return false;
    }
    return (offset + opportunities.length) < _totalCount;
  }

  /// One-based index of the first record on the current page.
  int get startRecord => offset + 1;

  /// One-based index of the last record on the current page, or 0 when nothing is loaded.
  int get endRecord {
    if (opportunities.isEmpty) return 0;
    return (offset + opportunities.length).clamp(0, _totalCount);
  }

  /// Number of pages: records over [limit], or the number of groups over [limit] while grouped.
  int get totalPages {
    if (_currentGroupBy != GroupByOption.none) {
      return (_groupedOpportunities.keys.length / limit).ceil();
    }
    return (_totalCount / limit).ceil();
  }

  /// One-based number of the current page.
  int get currentPageNumber => _currentPage + 1;

  /// Sets the grouping option and applies grouping.
  void setGroupBy(GroupByOption groupBy) {
    _currentGroupBy = groupBy;
    _currentPage = 0;
    _applyGrouping();
    notifyListeners();
  }

  /// Toggles expansion state of a group.
  void toggleGroupExpansion(String groupKey) {
    _groupExpansionState[groupKey] = !(_groupExpansionState[groupKey] ?? true);
    notifyListeners();
  }

  /// Writes `priority` of the `crm.lead` [leadId] to [newPriority] and updates the loaded record; errors are swallowed.
  Future<void> updatePriority({
    required int leadId,
    required int newPriority,
  }) async {
    try {
      await CompanySessionManager.callKwWithCompany({
        'model': 'crm.lead',
        'method': 'write',
        'args': [
          [leadId],
          {'priority': newPriority.toString()}
        ],
        'kwargs': {},
      });

      final index = opportunities.indexWhere((e) => e['id'] == leadId);

      if (index != -1) {
        opportunities[index]['priority'] = newPriority.toString();
        notifyListeners();
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    searchController.dispose();
    _stageOpportunityData.clear();
    opportunities.clear();

    super.dispose();
  }

  /// Clears all opportunities and grouping data.
  void clearAll() {
    hasPartnerAssignment = null;
    opportunities.clear();
    _groupedOpportunities.clear();
    _groupExpansionState.clear();
    _stageOpportunityData.clear();
    _currentPage = 0;
    _totalCount = 0;
    // A new list rather than clear(): setSelectedFilters stores an
    // unmodifiable one.
    _selectedFilters = [];
    searchController.clear();
    isLoading = false;
    hasError = false;
    catchError = null;
    _currentGroupBy = GroupByOption.none;
    // refreshOpportunities re-runs this domain, so the previous account's
    // filters would otherwise come back on the first refresh.
    lastFilter = [];
    resetAllFilters();
    resetPagination();

    notifyListeners();
  }

  /// Resets pagination values.
  void resetPagination() {
    offset = 0;
    _currentPage = 0;
    notifyListeners();
  }

  /// Fetches the opportunities without pagination, as the Kanban and graph views need every record.
  Future<void> initializeopportunitylist(
      BuildContext context, bool isCrm) async {
    await getOpportunities(
        context: context,
        isOpportunity: true,
        isLead: false,
        disablePagination: true);
  }

  /// Re-runs the last opportunity query (same filters, search, grouping and
  /// page) so every pipeline view picks up records changed elsewhere, e.g. a
  /// lead converted to an opportunity.
  Future<void> refreshOpportunities(BuildContext context) async {
    if (lastFilter.isEmpty) {
      await getOpportunities(
          context: context,
          isOpportunity: true,
          isLead: false,
          disablePagination: true);
      return;
    }
    // lastFilter already holds the full domain, so switch off every flag
    // that would rebuild parts of it.
    await getOpportunities(
      context: context,
      isOpportunity: false,
      isLead: false,
      pipelinefilters: false,
      stagefilters: false,
      customFilter: lastFilter,
      disablePagination: selectedViewIndex == 0,
    );
  }

  /// Updates the selected pipeline index.
  void pipelineIndexChange(int index) {
    selectedindexpipeline = index;
    notifyListeners();
  }

  /// Fetches `crm.lead` opportunities from Odoo for the given filters and loads related data.
  ///
  /// Builds the domain from the filter flags, [customFilter], [salespersinId] and
  /// [searchText], counts the matches, reads the current page (or every record
  /// when grouped or [disablePagination]) and refreshes [activityNames],
  /// [crmStages], the currency symbols and the per-stage graph totals. Results are
  /// cached in Isar, except for searches. Only the newest call may apply its
  /// result. When the request fails the cached copy is used; returns false when
  /// nothing could be loaded or the call was superseded.
  Future<bool> getOpportunities({
    bool fromScroll = false,
    bool isPop = false,
    bool loading = false,
    BuildContext? context,
    bool isLead = false,
    bool isOpportunity = true,
    bool toogglepipeline = false,
    bool pipelinefilters = true,
    bool unAssigned = false,
    bool partnerassigned = false,
    bool opeopportunity = false,
    bool stagefilters = true,
    bool won = false,
    bool lost = false,
    OdooClient? rawclient,
    bool ongoing = false,
    bool datefilters = false,
    bool monthNow = false,
    bool beforeMonth = false,
    bool beforetwoMonth = false,
    bool datefilterclose = false,
    bool monthNowclose = false,
    bool beforeMonthclose = false,
    bool beforetwoMonthclose = false,
    String searchText = "",
    bool currentmonthExpected = false,
    bool monthbeforeExpected = false,
    bool monthbeforetwoExpected = false,
    bool showExpectedDate = false,
    List? customFilter,
    int? salespersinId,
    bool isPipeline = true,
    bool disablePagination = false,
    bool forceRefresh = false,
  }) async {
    hasError = false;
    catchError = null;

    // Search and clear can overlap; only the newest request may apply its
    // result, or a slow earlier search lands over the cleared list.
    final int fetchSeq = ++_fetchSeq;

    // True once a newer request has started. The caller that asked to close
    // its dialog on completion (isPop) still gets that, since it has nothing
    // else to wait for.
    bool superseded() {
      if (fetchSeq == _fetchSeq) return false;
      if (isPop && context != null && context.mounted) {
        Navigator.pop(context);
      }
      return true;
    }

    if (loading || opportunities.isEmpty) {
      isLoading = true;
      notifyListeners();
    }

    try {
      // `opportunities` is left as-is until fresh data arrives below, so the
      // previous list stays visible instead of flashing an empty state.
      OdooClient? client;
      if (context == null) {
        client = rawclient;
      } else {
        client = await context.read<OdooClientManager>().ensureClient();
      }

      List<dynamic> filters = [];

      if (customFilter != null) {
        filters = [...customFilter];
      }

      if (isLead) {
        filters.add(['type', '=', 'lead']);
      }

      if (isOpportunity) {
        filters.add(['type', '=', 'opportunity']);
      }

      if (isOpportunity && isLead) {
        filters.clear();
        filters.add("|");
        filters.add(['type', '=', 'lead']);
        filters.add(['type', '=', 'opportunity']);
      }

      List filterspipeline = CustomFilters().getPipelineFilter(
          pipelinefilters: pipelinefilters,
          isPipeline: isPipeline,
          unAssigned: unAssigned,
          partnerassigned: partnerassigned,
          opeopportunity: opeopportunity,
          userId: client!.sessionId!.userId);

      filters = [...filters, ...filterspipeline];

      if (stagefilters) {
        List<dynamic> stage = CustomFilters().getStageFilters(
            stagefilters: stagefilters, lost: lost, won: won, onGoing: ongoing);

        filters = [...filters, ...stage];
      }
      List<dynamic> alldatefilterList = CustomFilters().getLeadDateFilters(
          leaddatefilters: datefilters,
          leadmonthNow: monthNow,
          leadbeforeMonth: beforeMonth,
          leadbeforetwoMonth: beforetwoMonth);
      List<dynamic> alldatefilterListClose = CustomFilters()
          .getLeadDateFiltersClose(
              leaddatefiltersclose: datefilterclose,
              leadmonthNowclose: monthNowclose,
              leadbeforeMonthclose: beforeMonthclose,
              leadbeforetwoMonthclose: beforetwoMonthclose);

      List<dynamic> filterExpectedDate = CustomFilters().getLeadExpectedClosing(
          expectedClosingBool: showExpectedDate,
          leadmonthNowexpected: currentmonthExpected,
          leadbeforeMonthexpected: monthbeforeExpected,
          leadbeforetwoexpected: monthbeforetwoExpected);

      List<dynamic> mergeDateFilters = CustomFilters().mergeDateFilters(
          leadDateFilterExpected: filterExpectedDate,
          leaddatefilterExpected: showExpectedDate,
          leaddatefilters: datefilters,
          leaddatefiltersclose: datefilterclose,
          leadDateFilters: alldatefilterList,
          leadDateFiltersClose: alldatefilterListClose);

      filters = [...filters, ...mergeDateFilters];
      if (salespersinId != null) {
        filters.add(['user_id', '=', salespersinId]);
      }

      final hasStageFilter = filters.any((f) =>
          f is List && f.length == 3 && f[0] == 'stage_id' && f[1] == '!=');
      if (!hasStageFilter) {
        filters.add(['stage_id', '!=', false]);
      }

      if (searchText.isNotEmpty) {
        filters.add('|');
        filters.add(['name', 'ilike', '%$searchText']);
        filters.add(['team_id', 'ilike', '%$searchText']);
      }
      lastFilter = filters;
      List<String> fieldsToFetch = [
        'name',
        'phone',
        'mobile',
        'email_from',
        'city',
        'country_id',
        'team_id',
        'user_id',
        'probability',
        'partner_id',
        'priority',
        'tag_ids',
        'date_open',
        'date_closed',
        'activity_date_deadline',
        'activity_ids',
        'activity_type_id',
        'activity_state',
        'activity_user_id',
        'activity_summary',
        'expected_revenue',
        'prorated_revenue',
        'description',
        'contact_name',
        'active',
        'type',
        'create_date',
        'stage_id',
        'day_close',
        'recurring_revenue_monthly',
        'recurring_revenue_monthly_prorated',
        'recurring_revenue_prorated',
        'recurring_revenue',
        'date_deadline',
      ];

      try {
        final countResponse = await CompanySessionManager.callKwWithCompany({
          'model': 'crm.lead',
          'method': 'search_count',
          'args': [filters],
          'kwargs': {},
        });

        _totalCount = countResponse ?? 0;
      } catch (e) {
        _totalCount = 0;
      }

      int fetchLimit = disablePagination ? 0 : limit;
      int fetchOffset = disablePagination ? 0 : offset;

      if (_currentGroupBy != GroupByOption.none || disablePagination) {
        fetchLimit = 0;
        fetchOffset = 0;
      }

      dynamic opportunityDetailsRaw;
      try {
        opportunityDetailsRaw = await CompanySessionManager.callKwWithCompany({
          'model': 'crm.lead',
          'method': 'search_read',
          'args': [filters],
          'kwargs': {
            'fields': fieldsToFetch,
            'limit': fetchLimit,
            'offset': fetchOffset,
          },
        });
      } catch (e) {
        if (e.toString().contains('mobile')) {
          fieldsToFetch.remove('mobile');
          opportunityDetailsRaw =
              await CompanySessionManager.callKwWithCompany({
            'model': 'crm.lead',
            'method': 'search_read',
            'args': [filters],
            'kwargs': {
              'fields': fieldsToFetch,
              'limit': fetchLimit,
              'offset': fetchOffset,
            },
          });
        } else {
          rethrow;
        }
      }

      // A newer search/clear has started since this request went out.
      if (superseded()) return false;

      // The cache is the offline copy of the full list, so it never holds
      // search results. Best-effort: a record it can't store must not abort
      // showing the fetched list, which is what left the searched rows on
      // screen after clearing the search.
      if (searchText.isEmpty) {
        try {
          final opportunityCacheObjects = opportunityDetailsRaw
              .map((e) =>
                  OpportunityModelIsarCache.fromJson(e.cast<String, dynamic>()))
              .toList()
              .cast<OpportunityModelIsarCache>();
          await IsarService.saveOpportunitiesCache(opportunityCacheObjects);
        } catch (_) {}
      }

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
        await IsarService.saveActivityNames(activityNames);
      }

      final stageResponse = await CompanySessionManager.callKwWithCompany({
        'model': 'crm.stage',
        'method': 'search_read',
        'args': [[]],
        'kwargs': {
          'fields': ['id', 'name', 'sequence'],
          'order': 'sequence asc',
        },
      });
      if (stageResponse is List) {
        crmStages = List<Map<String, dynamic>>.from(stageResponse);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('crm_stages', json.encode(crmStages));
      }

      if (opportunityDetailsRaw != null && opportunityDetailsRaw is List) {
        final Set<int> uniquePartnerIds = {};
        for (final q in opportunityDetailsRaw) {
          if (q['partner_id'] is List && q['partner_id'].isNotEmpty) {
            uniquePartnerIds.add(q['partner_id'][0] as int);
          }
        }

        // The currency lookup is optional; skip it if the check can't answer.
        bool isInstalled;
        try {
          isInstalled = await AppInstallCheck().isModuleInstalled('sale');
        } catch (_) {
          isInstalled = false;
        }
        if (isInstalled && uniquePartnerIds.isNotEmpty) {
          final partnerResponse =
              await CompanySessionManager.callKwWithCompany({
            'model': 'res.partner',
            'method': 'search_read',
            'args': [
              [
                ['id', 'in', uniquePartnerIds.toList()]
              ]
            ],
            'kwargs': {
              'fields': ['id', 'currency_id'],
            },
          });

          final Set<int> uniqueCurrencyIds = {};
          for (final p in partnerResponse) {
            if (p['currency_id'] is List && p['currency_id'].isNotEmpty) {
              uniqueCurrencyIds.add(p['currency_id'][0] as int);
            }
          }

          Map<int, String> currencyIdToSymbol = {};
          if (uniqueCurrencyIds.isNotEmpty) {
            final currencyResponse =
                await CompanySessionManager.callKwWithCompany({
              'model': 'res.currency',
              'method': 'search_read',
              'args': [
                [
                  ['id', 'in', uniqueCurrencyIds.toList()]
                ]
              ],
              'kwargs': {
                'fields': ['id', 'symbol'],
              },
            });
            currencyIdToSymbol = {
              for (final c in currencyResponse)
                if (c['id'] != null && c['symbol'] != null)
                  c['id'] as int: c['symbol'] as String
            };
          }

          partnerCurrencySymbolMap = {
            for (final p in partnerResponse)
              if (p['id'] != null &&
                  p['currency_id'] is List &&
                  p['currency_id'].isNotEmpty)
                p['id'] as int:
                    currencyIdToSymbol[p['currency_id'][0] as int] ?? ''
          };
        }

        // The lookups above are awaited too, so check again before applying.
        if (superseded()) return false;

        final opportunityDetails = opportunityDetailsRaw.map((opportunity) {
          return opportunity.map(
              (key, value) => MapEntry(key, value == false ? null : value));
        }).toList();

        List<Map<dynamic, dynamic>> updatedOpportunities =
            mapOpportunitiesimagesnull(opportunityDetails);

        opportunities = updatedOpportunities;

        opportunities = opportunities.toSet().toList();

        if (disablePagination || opportunities.length < fetchLimit) {
          _totalCount = offset + opportunities.length;
        } else if (_totalCount == 0 && opportunities.isNotEmpty) {
          _totalCount = offset + opportunities.length + 1;
        }

        _applyGrouping();

        List<OpportunityModel> opportunitiesReport = opportunityDetailsRaw
            .map<OpportunityModel>((data) => OpportunityModel.fromJson(data))
            .toList();

        Map<String, int> stageCounts = {};

        Map<String, double> stageDayCloseTotal = {};
        Map<String, double> stageExpectedRevenue = {};
        Map<String, double> stageRecurringRevenueMonthly = {};
        Map<String, double> stageProbability = {};
        Map<String, double> stageRecurringRevenueMonthlyProrated = {};
        Map<String, double> stageRecurringRevenueProrated = {};
        Map<String, double> stageProratedRevenue = {};
        Map<String, double> stageRecurringRevenue = {};

        for (var opportunity in opportunitiesReport) {
          String stageName = opportunity.stageName;

          stageCounts[stageName] = (stageCounts[stageName] ?? 0) + 1;

          stageDayCloseTotal[stageName] =
              (stageDayCloseTotal[stageName] ?? 0) + opportunity.dayClose;
          stageExpectedRevenue[stageName] =
              (stageExpectedRevenue[stageName] ?? 0) +
                  opportunity.expectedRevenue;
          stageRecurringRevenueMonthly[stageName] =
              (stageRecurringRevenueMonthly[stageName] ?? 0) +
                  opportunity.recurringRevenueMonthly;
          stageProbability[stageName] =
              (stageProbability[stageName] ?? 0) + opportunity.probability;
          stageRecurringRevenueMonthlyProrated[stageName] =
              (stageRecurringRevenueMonthlyProrated[stageName] ?? 0) +
                  opportunity.recurringRevenueMonthlyProrated;
          stageRecurringRevenueProrated[stageName] =
              (stageRecurringRevenueProrated[stageName] ?? 0) +
                  opportunity.recurringRevenueProrated;
          stageProratedRevenue[stageName] =
              (stageProratedRevenue[stageName] ?? 0) +
                  opportunity.proratedRevenue;
          stageRecurringRevenue[stageName] =
              (stageRecurringRevenue[stageName] ?? 0) +
                  opportunity.recurringRevenue;
        }

        _stageOpportunityData = stageCounts.entries.map((e) {
          String stage = e.key;
          return {
            'stage': stage,
            'count': e.value,
            'total_day_close': stageDayCloseTotal[stage] ?? 0,
            'total_expected_revenue': stageExpectedRevenue[stage] ?? 0,
            'recurring_revenue_monthly':
                stageRecurringRevenueMonthly[stage] ?? 0,
            'probability': stageProbability[stage] ?? 0,
            'recurring_revenue_monthly_prorated':
                stageRecurringRevenueMonthlyProrated[stage] ?? 0,
            'recurring_revenue_prorated':
                stageRecurringRevenueProrated[stage] ?? 0,
            'prorated_revenue': stageProratedRevenue[stage] ?? 0,
            'recurring_revenue': stageRecurringRevenue[stage] ?? 0,
          };
        }).toList();
        final graphData = _stageOpportunityData.map((stageMap) {
          return OpportunityModelIsarGraph()
            ..stageName = stageMap['stage']
            ..count = (stageMap['count'] ?? 0)
            ..expectedRevenue =
                (stageMap['total_expected_revenue'] ?? 0).toDouble()
            ..recurringRevenueMonthly =
                (stageMap['recurring_revenue_monthly'] ?? 0).toDouble()
            ..recurringRevenue = (stageMap['recurring_revenue'] ?? 0).toDouble()
            ..probability = (stageMap['probability'] ?? 0).toDouble()
            ..dayClose = (stageMap['total_day_close'] ?? 0).toDouble()
            ..recurringRevenueMonthlyProrated =
                (stageMap['recurring_revenue_monthly_prorated'] ?? 0).toDouble()
            ..recurringRevenueProrated =
                (stageMap['recurring_revenue_prorated'] ?? 0).toDouble()
            ..proratedRevenue = (stageMap['prorated_revenue'] ?? 0).toDouble();
        }).toList();

        await IsarService.saveOpportunitiesGraph(graphData);

        isLoading = false;

        notifyListeners();

        if (isPop) {
          if (context!.mounted) {
            Navigator.pop(context);
          }
        }
        return true;
      }

      return true;
    } catch (e) {
      if (fetchSeq != _fetchSeq) return false;
      _selectedFilters = [];
      bool success = false;
      if (opportunities.isEmpty && selectedFilters.isEmpty) {
        final bool hasCacheData = await getOpportunityDataFromIsar();
        if (hasCacheData) {
          success = true;
        } else {
          success = false;
        }
      }
      if (success == false) {
        if (selectedFilters.isEmpty) {
          final prefs = await SharedPreferences.getInstance();
          final String? url = prefs.getString('url');

          catchError = await ErrorHandler.handleException(e, uri: url);

          if (opportunities.isEmpty) {
            Future.delayed(const Duration(seconds: 2), () {
              isLoading = false;
              hasError = true;
              notifyListeners();
            });
          }
        } else {
          opportunities = [];
        }
      }
      return success;
    } finally {
      // A superseded request leaves the flags to the newer one, which is
      // still running.
      if (fetchSeq == _fetchSeq) {
        isLoading = false;
        _isSearchPending = false;
        notifyListeners();
      }
    }
  }

  /// Parses the major version number from a server version string.
  int parseMajorVersion(String serverVersion) {
    final match = RegExp(r'\d+').firstMatch(serverVersion);
    if (match != null) {
      return int.tryParse(match.group(0)!) ?? 0;
    }
    return 0;
  }

  /// Whether the server's crm.lead has `partner_assigned_id`, which only the
  /// Partner Assignment module (website_crm_partner_assign) adds — without
  /// it the "Partner Assigned" filter can't be searched. Null until checked.
  bool? hasPartnerAssignment;

  /// Fills [hasPartnerAssignment] once per account.
  Future<void> checkPartnerAssignment() async {
    if (hasPartnerAssignment != null) return;
    try {
      final fields = await CompanySessionManager.callKwWithCompany({
        'model': 'crm.lead',
        'method': 'fields_get',
        'args': [
          ['partner_assigned_id']
        ],
        'kwargs': {
          'attributes': ['type']
        },
      });
      hasPartnerAssignment =
          fields is Map && fields.containsKey('partner_assigned_id');
      notifyListeners();
    } catch (_) {
      // Unknown (offline, expired session): asked again on the next visit.
    }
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

  /// Deletes the `crm.lead` with [id] on the server and removes it from [opportunities].
  ///
  /// Errors are swallowed and leave the list unchanged.
  Future<void> deleteOpportunity(int id) async {
    try {
      await CompanySessionManager.callKwWithCompany({
        'model': 'crm.lead',
        'method': 'unlink',
        'args': [
          [id]
        ],
        'kwargs': {},
      });

      opportunities.removeWhere((lead) => lead['id'] == id);

      notifyListeners();
    } catch (_) {}
  }

  /// Fills [stageOpportunityData] from the cached per-stage graph rows in Isar.
  Future<void> getGraphDataFromIsar() async {
    final cachedGraphItems = await IsarService.getCachedOpportunitiesGraph();

    _stageOpportunityData = cachedGraphItems.map((e) {
      return {
        'stage': e.stageName ?? 'Unknown',
        'count': e.count,
        'total_day_close': e.dayClose,
        'total_expected_revenue': e.expectedRevenue,
        'recurring_revenue_monthly': e.recurringRevenueMonthly,
        'probability': e.probability,
        'recurring_revenue_monthly_prorated': e.recurringRevenueMonthlyProrated,
        'recurring_revenue_prorated': e.recurringRevenueProrated,
        'prorated_revenue': e.proratedRevenue,
        'recurring_revenue': e.recurringRevenue,
      };
    }).toList();
  }

  /// Loads the opportunities, activity type names, stages and graph data from the Isar cache.
  ///
  /// Returns true when at least one cached opportunity was found.
  Future<bool> getOpportunityDataFromIsar() async {
    final cachedItems = await IsarService.getCachedOpportunitiesCache();

    opportunities = cachedItems.map((item) {
      return {
        'id': item.serverId,
        'name': item.name,
        'phone': item.phone,
        'mobile': item.mobile,
        'email_from': item.emailFrom,
        'city': item.city,
        'country_id':
            item.countryId != null ? [item.countryId, item.countryName] : null,
        'team_id': item.teamId != null ? [item.teamId, item.teamName] : null,
        'user_id': item.userId != null ? [item.userId, item.userName] : null,
        'probability': item.probability,
        'partner_id':
            item.partnerId != null ? [item.partnerId, item.partnerName] : null,
        'priority': item.priority,
        'tag_ids': item.tagIds ?? [],
        'date_open': item.dateOpen,
        'date_closed': item.dateClosed,
        'activity_date_deadline': item.activityDateDeadline,
        'activity_ids': item.activityIds ?? [],
        'activity_type_id': item.activityTypeId != null
            ? [item.activityTypeId, item.activityTypeName]
            : null,
        'activity_state': item.activityState,
        'activity_user_id': item.activityUserId != null
            ? [item.activityUserId, item.activityUserName]
            : null,
        'expected_revenue': item.expectedRevenue,
        'prorated_revenue': item.proratedRevenue,
        'description': item.description,
        'contact_name': item.contactName,
        'active': item.active,
        'type': item.type,
        'create_date': item.createDate,
        'stage_id':
            item.stageId != null ? [item.stageId, item.stageName] : null,
        'day_close': item.dayClose,
        'recurring_revenue_monthly': item.recurringRevenueMonthly,
        'recurring_revenue_monthly_prorated':
            item.recurringRevenueMonthlyProrated,
        'recurring_revenue_prorated': item.recurringRevenueProrated,
        'recurring_revenue': item.recurringRevenue,
        'date_deadline': item.dateDeadline,
        'user_image': null,
      };
    }).toList();
    activityNames = await IsarService.getActivityNames();
    final prefs = await SharedPreferences.getInstance();
    final stagesJson = prefs.getString('crm_stages');
    if (stagesJson != null) {
      crmStages = List<Map<String, dynamic>>.from(json.decode(stagesJson));
    }
    await getGraphDataFromIsar();
    if (opportunities.isNotEmpty && _totalCount == 0) {
      _totalCount = opportunities.length;
    }
    notifyListeners();
    opportunities = mapOpportunitiesimagesnull(opportunities);
    _applyGrouping();
    if (opportunities.isNotEmpty) {
      return true;
    } else {
      return false;
    }
  }

  /// Applies grouping logic to opportunities.
  void _applyGrouping() {
    _groupedOpportunities.clear();

    if (_currentGroupBy == GroupByOption.none) {
      return;
    }

    for (var opportunity in opportunities) {
      String groupKey = _getGroupKey(opportunity, _currentGroupBy);

      if (!_groupedOpportunities.containsKey(groupKey)) {
        _groupedOpportunities[groupKey] = [];
        if (!_groupExpansionState.containsKey(groupKey)) {
          _groupExpansionState[groupKey] = true;
        }
      }

      _groupedOpportunities[groupKey]!.add(opportunity);
    }

    final sortedKeys = _groupedOpportunities.keys.toList()..sort();
    final sortedGroups = <String, List<Map<dynamic, dynamic>>>{};
    for (String key in sortedKeys) {
      sortedGroups[key] = _groupedOpportunities[key]!;
    }
    _groupedOpportunities = sortedGroups;
  }

  /// Generates a group key for a given opportunity based on `GroupByOption`.
  String _getGroupKey(
      Map<dynamic, dynamic> opportunity, GroupByOption groupBy) {
    switch (groupBy) {
      case GroupByOption.stage:
        return opportunity['stage_id'] != null &&
                opportunity['stage_id'] is List
            ? opportunity['stage_id'][1]?.toString() ?? 'Undefined'
            : 'Undefined';

      case GroupByOption.salesperson:
        return opportunity['user_id'] != null && opportunity['user_id'] is List
            ? opportunity['user_id'][1]?.toString() ?? 'Unassigned'
            : 'Unassigned';

      case GroupByOption.team:
        return opportunity['team_id'] != null && opportunity['team_id'] is List
            ? opportunity['team_id'][1]?.toString() ?? 'No Team'
            : 'No Team';

      case GroupByOption.priority:
        final priority = opportunity['priority']?.toString() ?? '0';
        switch (priority) {
          case '0':
            return 'Low Priority';
          case '1':
            return 'Normal Priority';
          case '2':
            return 'High Priority';
          case '3':
            return 'Urgent Priority';
          default:
            return 'No Priority';
        }

      case GroupByOption.partner:
        return opportunity['partner_id'] != null &&
                opportunity['partner_id'] is List
            ? opportunity['partner_id'][1]?.toString() ?? 'No Customer'
            : 'No Customer';

      case GroupByOption.country:
        return opportunity['country_id'] != null &&
                opportunity['country_id'] is List
            ? opportunity['country_id'][1]?.toString() ?? 'No Country'
            : 'No Country';

      case GroupByOption.createDate:
        if (opportunity['create_date'] != null) {
          try {
            final date = DateTime.parse(opportunity['create_date']);
            return DateFormat('MMMM yyyy').format(date);
          } catch (e) {
            return 'Invalid Date';
          }
        }
        return 'No Date';

      case GroupByOption.expectedRevenue:
        final revenue = opportunity['expected_revenue'] ?? 0.0;
        if (revenue == 0) return 'No Revenue';
        if (revenue < 1000) return 'Under \$1K';
        if (revenue < 10000) return '\$1K - \$10K';
        if (revenue < 50000) return '\$10K - \$50K';
        if (revenue < 100000) return '\$50K - \$100K';
        return 'Over \$100K';

      case GroupByOption.probability:
        final prob = opportunity['probability'] ?? 0.0;
        if (prob == 0) return '0%';
        if (prob <= 25) return '1% - 25%';
        if (prob <= 50) return '26% - 50%';
        if (prob <= 75) return '51% - 75%';
        if (prob <= 99) return '76% - 99%';
        return '100%';

      default:
        return 'Other';
    }
  }

  /// Calculates total expected revenue for a group of opportunities.
  double getGroupTotalRevenue(List<Map<dynamic, dynamic>> groupOpportunities) {
    double total = 0.0;
    for (var opportunity in groupOpportunities) {
      final revenue = opportunity['expected_revenue'];
      if (revenue != null) {
        total += (revenue is double) ? revenue : (revenue as num).toDouble();
      }
    }
    return total;
  }

  /// Returns sorted group keys based on grouping type.
  List<String> getSortedGroupKeys() {
    final keys = _groupedOpportunities.keys.toList();

    switch (_currentGroupBy) {
      case GroupByOption.priority:
        keys.sort((a, b) {
          const priorityOrder = {
            'Urgent Priority': 0,
            'High Priority': 1,
            'Normal Priority': 2,
            'Low Priority': 3,
            'No Priority': 4,
          };
          return (priorityOrder[a] ?? 999).compareTo(priorityOrder[b] ?? 999);
        });
        break;

      case GroupByOption.expectedRevenue:
        keys.sort((a, b) {
          const revenueOrder = {
            'Over \$100K': 0,
            '\$50K - \$100K': 1,
            '\$10K - \$50K': 2,
            '\$1K - \$10K': 3,
            'Under \$1K': 4,
            'No Revenue': 5,
          };
          return (revenueOrder[a] ?? 999).compareTo(revenueOrder[b] ?? 999);
        });
        break;

      case GroupByOption.probability:
        keys.sort((a, b) {
          const probOrder = {
            '100%': 0,
            '76% - 99%': 1,
            '51% - 75%': 2,
            '26% - 50%': 3,
            '1% - 25%': 4,
            '0%': 5,
          };
          return (probOrder[a] ?? 999).compareTo(probOrder[b] ?? 999);
        });
        break;

      default:
        keys.sort();
    }

    return keys;
  }

  /// Sets `user_image` to null on every record in [opportunityDetails] and returns them as maps.
  List<Map<dynamic, dynamic>> mapOpportunitiesimagesnull(
      List<dynamic> opportunityDetails) {
    List<Map<dynamic, dynamic>> updatedOpportunities = [];

    for (var opportunity in opportunityDetails) {
      opportunity['user_image'] = null;

      updatedOpportunities.add(opportunity as Map<dynamic, dynamic>);
    }

    return updatedOpportunities;
  }

  /// Updates the stage of an opportunity on the server and locally.
  Future<bool> updateOpportunityStage({
    required BuildContext context,
    required int opportunityId,
    required int newStageId,
    required String newStageName,
  }) async {
    try {
      await sessionService.callKwWithCompanyUpdate({
        'model': 'crm.lead',
        'method': 'write',
        'args': [
          [opportunityId],
          {'stage_id': newStageId}
        ],
        'kwargs': {},
      });

      final opportunityIndex =
          opportunities.indexWhere((opp) => opp['id'] == opportunityId);
      if (opportunityIndex != -1) {
        opportunities[opportunityIndex]
            ['stage_id'] = [newStageId, newStageName];
        _applyGrouping();
        notifyListeners();
      }

      return true;
    } catch (e) {
      if (context.mounted) {
        CustomSnackbar.showError(context, 'Failed to update stage: $e');
      }
      return false;
    }
  }

  /// Optimistically updates the stage locally before server confirmation.
  void optimisticallyUpdateStage({
    required int opportunityId,
    required int newStageId,
    required String newStageName,
  }) {
    final opportunityIndex =
        opportunities.indexWhere((opp) => opp['id'] == opportunityId);
    if (opportunityIndex != -1) {
      opportunities[opportunityIndex]['stage_id'] = [newStageId, newStageName];
      _applyGrouping();
      notifyListeners();
    }
  }

  /// Rolls back a stage update locally in case of failure.
  void rollbackStageUpdate({
    required int opportunityId,
    required int originalStageId,
    required String originalStageName,
  }) {
    final opportunityIndex =
        opportunities.indexWhere((opp) => opp['id'] == opportunityId);
    if (opportunityIndex != -1) {
      opportunities[opportunityIndex]
          ['stage_id'] = [originalStageId, originalStageName];
      _applyGrouping();
      notifyListeners();
    }
  }

  /// Creates a new CRM stage on the server.
  Future<bool> createCrmStage({
    required BuildContext context,
    required String stageName,
  }) async {
    try {
      final existingStages = await sessionService.callKwWithCompanyDynamic({
        'model': 'crm.stage',
        'method': 'search_read',
        'args': [[]],
        'kwargs': {
          'fields': ['sequence'],
          'order': 'sequence desc',
          'limit': 1,
        },
      });

      int nextSequence = 10;
      if (existingStages.isNotEmpty) {
        nextSequence = (existingStages[0]['sequence'] ?? 0) + 10;
      }

      await sessionService.callKwWithCompany({
        'model': 'crm.stage',
        'method': 'create',
        'args': [
          {
            'name': stageName,
            'sequence': nextSequence,
          }
        ],
        'kwargs': {},
      });

      if (context.mounted) {
        await _refreshStages(context);
      }
      return true;
    } catch (e) {
      if (context.mounted) {
        CustomSnackbar.showError(context, 'Failed to create stage: $e');
      }
      return false;
    }
  }

  /// Retrieves the list of CRM stages.
  ///
  /// Always fetches fresh from the server first (stages can be added/renamed
  /// on the backend at any time), falling back to the last-known cached list
  /// only when the live fetch fails (e.g. offline).
  Future<List<Map<String, dynamic>>> getCrmStages(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();

    try {
      final result = await CompanySessionManager.callKwWithCompany({
        'model': 'crm.stage',
        'method': 'search_read',
        'args': [[]],
        'kwargs': {
          'fields': ['id', 'name', 'sequence'],
          'order': 'sequence asc',
        },
      });

      if (result is List) {
        crmStages = List<Map<String, dynamic>>.from(result);
        await prefs.setString('crm_stages', json.encode(crmStages));
      }
    } catch (_) {
      if (crmStages.isEmpty) {
        final stagesJson = prefs.getString('crm_stages');
        if (stagesJson != null) {
          crmStages =
              List<Map<String, dynamic>>.from(json.decode(stagesJson));
        }
      }
    }

    return crmStages;
  }

  /// Re-reads the stages so the Kanban columns follow a stage change at once.
  Future<void> _refreshStages(BuildContext context) async {
    await getCrmStages(context);
    notifyListeners();
  }

  /// Updates the name of an existing CRM stage.
  Future<bool> updateCrmStage({
    required BuildContext context,
    required int stageId,
    required String stageName,
  }) async {
    try {
      await sessionService.callKwWithCompanyUpdate({
        'model': 'crm.stage',
        'method': 'write',
        'args': [
          [stageId],
          {
            'name': stageName,
          }
        ],
        'kwargs': {},
      });

      if (context.mounted) {
        await _refreshStages(context);
      }
      return true;
    } catch (e) {
      if (context.mounted) {
        CustomSnackbar.showError(context, 'Failed to update stage: $e');
      }
      return false;
    }
  }

  /// Persists a new Kanban column order by rewriting `sequence` on each
  /// `crm.stage`, mirroring a column drag-reorder done in the Odoo web client.
  Future<bool> reorderCrmStages(List<Map<String, dynamic>> orderedStages) async {
    try {
      for (var i = 0; i < orderedStages.length; i++) {
        final newSequence = (i + 1) * 10;
        if (orderedStages[i]['sequence'] == newSequence) continue;

        final success = await sessionService.callKwWithCompanyUpdate({
          'model': 'crm.stage',
          'method': 'write',
          'args': [
            [orderedStages[i]['id']],
            {'sequence': newSequence},
          ],
          'kwargs': {},
        });
        if (!success) return false;

        orderedStages[i]['sequence'] = newSequence;
      }

      crmStages = List<Map<String, dynamic>>.from(orderedStages);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('crm_stages', json.encode(crmStages));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Returns the number of opportunities in a given stage.
  Future<int> searchCountFn(int stageId) async {
    final result = await sessionService.callKwWithCompany({
      'model': 'crm.lead',
      'method': 'search_count',
      'args': [
        [
          ['stage_id', '=', stageId],
          ['type', '=', 'opportunity'],
        ]
      ],
      'kwargs': {},
    });
    return result;
  }

  /// Deletes a CRM stage if it contains no opportunities.
  Future<bool> deleteCrmStage({
    required BuildContext context,
    required Future<int> Function(int) searchCountFn,
    required int stageId,
    required String stageName,
  }) async {
    try {
      final opportunitiesInStage = await searchCountFn(stageId);
      if (opportunitiesInStage > 0) {
        if (context.mounted) {
          CustomSnackbar.showWarning(context,
              'Cannot delete stage "$stageName". It contains $opportunitiesInStage opportunities.');
        }
        return false;
      }

      await sessionService.callKwWithCompanyUpdate({
        'model': 'crm.stage',
        'method': 'unlink',
        'args': [
          [stageId]
        ],
        'kwargs': {},
      });

      if (context.mounted) {
        await _refreshStages(context);
      }
      return true;
    } catch (e) {
      if (context.mounted) {
        CustomSnackbar.showError(context, 'Failed to delete stage: $e');
      }
      return false;
    }
  }

  /// Whether the user may add, rename/reorder, or delete pipeline stages.
  /// Mirrors the Odoo web Kanban, which hides those controls for users
  /// without the matching rights on crm.stage (e.g. Sales / User).
  bool canCreateStage = false;
  /// Whether the user may rename or reorder pipeline stages.
  bool canEditStage = false;
  /// Whether the user may delete pipeline stages.
  bool canDeleteStage = false;

  /// Loads [canCreateStage], [canEditStage] and [canDeleteStage].
  Future<void> loadStageAccess() async {
    final results = await Future.wait([
      _hasStageAccess('create'),
      _hasStageAccess('write'),
      _hasStageAccess('unlink'),
    ]);
    canCreateStage = results[0];
    canEditStage = results[1];
    canDeleteStage = results[2];
    notifyListeners();
  }

  /// Returns whether the user has the access right [operation] (`create`, `write` or `unlink`) on `crm.stage`; false when it cannot be determined.
  Future<bool> _hasStageAccess(String operation) async {
    // 18+ offer `has_access`, called on an empty recordset (the dispatcher
    // takes args[0] as the ids); up to 17 it's `check_access_rights`.
    for (final call in [
      {'method': 'has_access', 'args': [[], operation]},
      {'method': 'check_access_rights', 'args': [operation, false]},
    ]) {
      try {
        final result = await CompanySessionManager.callKwWithCompany({
          'model': 'crm.stage',
          ...call,
          'kwargs': {},
        });
        return result == true;
      } catch (_) {}
    }
    // Neither answered: hide the controls; the server would refuse anyway.
    return false;
  }

  /// Returns the stage ID for a given stage name.
  Future<int?> getStageIdByName(BuildContext context, String stageName) async {
    try {
      final stages = await getCrmStages(context);
      for (var stage in stages) {
        if (stage['name'] == stageName) {
          return stage['id'] as int;
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Goes to the next page in pagination and fetches opportunities.
  Future<void> goToNextPage({
    required BuildContext context,
    bool isOpportunity = true,
    bool isLead = false,
    String searchText = "",
    bool isPipeline = true,
    bool pipelinefilters = true,
    bool unAssigned = false,
    bool partnerassigned = false,
    bool opeopportunity = false,
    bool stagefilters = true,
    bool won = false,
    bool lost = false,
    bool ongoing = false,
    bool datefilters = false,
    bool monthNow = false,
    bool beforeMonth = false,
    bool beforetwoMonth = false,
    bool datefilterclose = false,
    bool monthNowclose = false,
    bool beforeMonthclose = false,
    bool beforetwoMonthclose = false,
    List? customFilter,
  }) async {
    if (!hasNextPage || isLoading) return;

    offset += limit;
    _currentPage++;

    await getOpportunities(
      context: context,
      isOpportunity: isOpportunity,
      isLead: isLead,
      searchText: searchText,
      isPipeline: isPipeline,
      pipelinefilters: pipelinefilters,
      unAssigned: unAssigned,
      partnerassigned: partnerassigned,
      opeopportunity: opeopportunity,
      stagefilters: stagefilters,
      won: won,
      lost: lost,
      ongoing: ongoing,
      datefilters: datefilters,
      monthNow: monthNow,
      beforeMonth: beforeMonth,
      beforetwoMonth: beforetwoMonth,
      datefilterclose: datefilterclose,
      monthNowclose: monthNowclose,
      beforeMonthclose: beforeMonthclose,
      beforetwoMonthclose: beforetwoMonthclose,
      customFilter: customFilter,
      loading: true,
    );
  }

  /// Goes to the previous page in pagination and fetches opportunities.
  Future<void> goToPreviousPage({
    required BuildContext context,
    bool isOpportunity = true,
    bool isLead = false,
    String searchText = "",
    bool isPipeline = true,
    bool pipelinefilters = true,
    bool unAssigned = false,
    bool partnerassigned = false,
    bool opeopportunity = false,
    bool stagefilters = true,
    bool won = false,
    bool lost = false,
    bool ongoing = false,
    bool datefilters = false,
    bool monthNow = false,
    bool beforeMonth = false,
    bool beforetwoMonth = false,
    bool datefilterclose = false,
    bool monthNowclose = false,
    bool beforeMonthclose = false,
    bool beforetwoMonthclose = false,
    List? customFilter,
  }) async {
    if (!hasPreviousPage || isLoading) return;

    offset -= limit;
    if (offset < 0) offset = 0;
    _currentPage--;

    await getOpportunities(
      context: context,
      isOpportunity: isOpportunity,
      isLead: isLead,
      searchText: searchText,
      isPipeline: isPipeline,
      pipelinefilters: pipelinefilters,
      unAssigned: unAssigned,
      partnerassigned: partnerassigned,
      opeopportunity: opeopportunity,
      stagefilters: stagefilters,
      won: won,
      lost: lost,
      ongoing: ongoing,
      datefilters: datefilters,
      monthNow: monthNow,
      beforeMonth: beforeMonth,
      beforetwoMonth: beforetwoMonth,
      datefilterclose: datefilterclose,
      monthNowclose: monthNowclose,
      beforeMonthclose: beforeMonthclose,
      beforetwoMonthclose: beforetwoMonthclose,
      customFilter: customFilter,
      loading: true,
    );
  }
}
