import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobo_crm/global_methods/dialog%20boxes/lead_creation_dialog.dart';
import 'package:mobo_crm/global_methods/widgets/active_filters_badge.dart';
import 'package:mobo_crm/global_methods/widgets/pagination_controls.dart';
import 'package:mobo_crm/global_methods/widgets/textfields/searchfield_widget.dart';

import 'package:mobo_crm/initilisation.dart';
import 'package:mobo_crm/screens/myActivities/activity/my_activity_view.dart';
import 'package:mobo_crm/screens/myActivities/activity/provider/activity_data_provider.dart';
import 'package:mobo_crm/screens/opportunity/providers/opportunity_data_provider.dart';
import 'package:mobo_crm/utils/app_theme.dart';
import 'package:mobo_crm/utils/snackbar.dart';
import 'package:provider/provider.dart';
import 'package:dropdown_button2/dropdown_button2.dart';

/// Main screen for displaying "My Activities" in different views (list, kanban, graph, calendar, schedule)
///
/// Provides functionality for:
/// - Searching activities
/// - Applying multiple filters (date, stage, activity type, lead type)
/// - Switching between different activity views
/// - Creating a new activity via floating action button
class MyActivitesMainScreen extends StatefulWidget {
  const MyActivitesMainScreen({super.key});

  @override
  State<MyActivitesMainScreen> createState() => _MyActivitesMainScreenState();
}

/// State for [MyActivitesMainScreen]; holds the filter-sheet selections and the list, kanban, graph, calendar and schedule views.
class _MyActivitesMainScreenState extends State<MyActivitesMainScreen> {
  @override
  void initState() {
    final activtyProvider =
        Provider.of<ActivityDataProvider>(context, listen: false);
    activtyProvider.canManageSkills();
    Provider.of<OpportunityDataProvider>(context, listen: false)
        .checkPartnerAssignment();
    if (activtyProvider.activityData.isEmpty) {
      activtyProvider.getActivityData(context: context);
    }
    super.initState();
  }

  /// Reloads the activity data from the server with the provider's current settings (pull-to-refresh).
  Future<void> _handleRefresh() async {
    final activityProvider =
        Provider.of<ActivityDataProvider>(context, listen: false);
    await activityProvider.getActivityData(context: context);
  }

  /// The view widgets, indexed like `ActivityDataProvider.viewItems`: list, kanban, graph, calendar, schedule.
  List<Widget> get _viewWidgets => [
        MyActivityListView(onRefresh: _handleRefresh),
        ActivityKanbanView(onRefresh: _handleRefresh),
        MyActivityGraphWidget(),
        MyActivityCalendarView(),
        MyActivityScheduleView(),
      ];

  /// Whether a closing-date (`date_closed`) month filter is applied.
  bool hasClosingDateFilters = false;
  /// Whether an assignment filter (my, unassigned or partner-assigned) is applied.
  bool hasLeadFilters = false;
  /// Whether a creation-date month filter is applied.
  bool hasCreationDateFilters = false;
  /// Whether the lost-stage filter is applied.
  bool hasStageFilters = false;
  /// Whether an activity-category filter (late, today or future) is applied.
  bool hasActivityCategoryFilters = false;

  /// Filter option: only records without a salesperson.
  bool filterUnassigned = false;
  /// Filter option: only records with an assigned partner (needs the Partner Assignment module).
  bool filterPartnerAssigned = false;
  /// Filter option: only the current user's activities; on by default.
  bool filterMyActivities = true;

  /// Filter option: only lost records.
  bool filterLost = false;

  /// Filter option: created in the current month.
  bool filterCurrentMonth = false;
  /// Filter option: created in the previous month.
  bool filterPreviousMonth = false;
  /// Filter option: created two months ago.
  bool filterTwoMonthsAgo = false;

  /// Filter option: closed in the previous month.
  bool filterPreviousMonthClose = false;
  /// Filter option: closed two months ago.
  bool filterTwoMonthsAgoClose = false;
  /// Filter option: closed in the current month.
  bool filterCurrentMonthClose = false;

  /// Filter option: activities whose deadline has passed.
  bool filterLateActivities = false;
  /// Filter option: activities due today.
  bool filterTodayActivities = false;
  /// Filter option: activities due in the future.
  bool filterFutureActivities = false;

  /// Displays the bottom sheet modal for filtering activities
  ///
  /// The bottom sheet provides multiple filters, including:
  /// - Assigned/unassigned activities
  /// - Lead status
  /// - Activity status (late, today, future)
  /// - Creation date and closing date filters
  void showFilterBottomSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    bool tempFilterUnassigned = filterUnassigned;
    bool tempFilterPartnerAssigned = filterPartnerAssigned;
    bool tempFilterMyActivities = filterMyActivities;

    DateTime now = DateTime.now();
    bool tempFilterLost = filterLost;

    bool tempFilterCurrentMonth = filterCurrentMonth;
    bool tempFilterPreviousMonth = filterPreviousMonth;
    bool tempFilterTwoMonthsAgo = filterTwoMonthsAgo;

    bool tempFilterPreviousMonthClose = filterPreviousMonthClose;
    bool tempFilterTwoMonthsAgoClose = filterTwoMonthsAgoClose;
    bool tempFilterCurrentMonthClose = filterCurrentMonthClose;

    bool tempFilterLateActivities = filterLateActivities;
    bool tempFilterTodayActivities = filterTodayActivities;
    bool tempFilterFutureActivities = filterFutureActivities;

    String currentMonth = DateFormat('MMMM yyyy').format(now);
    String previousMonth =
        DateFormat('MMMM yyyy').format(DateTime(now.year, now.month - 1, 1));
    String twoMonthsAgo =
        DateFormat('MMMM yyyy').format(DateTime(now.year, now.month - 2, 1));

    showModalBottomSheet(
      isScrollControlled: true,
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return Container(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              decoration: BoxDecoration(
                color: isDark ? AppTheme.darkSurface : Colors.grey[50],
                borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadius.lg)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 12, bottom: 8),
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color:
                                isDark ? Colors.grey[700] : Colors.grey[300],
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                    Text(
                      'Filter Opportunities',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).primaryColor,
                      ),
                    ),
                    const SizedBox(height: 16),

                    CheckboxListTile(
                      title: Text('My Activities',
                          style:
                              TextStyle(color: Theme.of(context).primaryColor)),
                      value: tempFilterMyActivities,
                      onChanged: (bool? value) {
                        setModalState(() {
                          tempFilterMyActivities = value ?? false;
                        });
                      },
                    ),

                    CheckboxListTile(
                      title: Text('Unassigned',
                          style:
                              TextStyle(color: Theme.of(context).primaryColor)),
                      value: tempFilterUnassigned,
                      onChanged: (bool? value) {
                        setModalState(() {
                          tempFilterUnassigned = value ?? false;
                        });
                      },
                    ),

                    // Needs the Partner Assignment module, as in Opportunities.
                    if (Provider.of<OpportunityDataProvider>(context,
                                    listen: false)
                                .hasPartnerAssignment ==
                            true ||
                        tempFilterPartnerAssigned)
                    CheckboxListTile(
                      title: Text('Partner Assigned',
                          style:
                              TextStyle(color: Theme.of(context).primaryColor)),
                      value: tempFilterPartnerAssigned,
                      onChanged: (bool? value) {
                        setModalState(() {
                          tempFilterPartnerAssigned = value ?? false;
                        });
                      },
                    ),

                    CheckboxListTile(
                      title: Text('Lost',
                          style:
                              TextStyle(color: Theme.of(context).primaryColor)),
                      value: tempFilterLost,
                      onChanged: (bool? value) {
                        setModalState(() {
                          tempFilterLost = value ?? false;
                        });
                      },
                    ),

                    CheckboxListTile(
                      title: Text('Late Activities',
                          style:
                              TextStyle(color: Theme.of(context).primaryColor)),
                      value: tempFilterLateActivities,
                      onChanged: (bool? value) {
                        setModalState(() {
                          tempFilterLateActivities = value ?? false;
                        });
                      },
                    ),
                    CheckboxListTile(
                      title: Text('Today Activities',
                          style:
                              TextStyle(color: Theme.of(context).primaryColor)),
                      value: tempFilterTodayActivities,
                      onChanged: (bool? value) {
                        setModalState(() {
                          tempFilterTodayActivities = value ?? false;
                        });
                      },
                    ),
                    CheckboxListTile(
                      title: Text('Future Activities',
                          style:
                              TextStyle(color: Theme.of(context).primaryColor)),
                      value: tempFilterFutureActivities,
                      onChanged: (bool? value) {
                        setModalState(() {
                          tempFilterFutureActivities = value ?? false;
                        });
                      },
                    ),
                    const SizedBox(height: 16),

                    ExpansionTile(
                      initiallyExpanded: hasCreationDateFilters,
                      title: Text("Creation Date",
                          style:
                              TextStyle(color: Theme.of(context).primaryColor)),
                      iconColor: Theme.of(context).primaryColor,
                      children: [
                        CheckboxListTile(
                          title: Text(currentMonth,
                              style: TextStyle(
                                  color: Theme.of(context).primaryColor)),
                          value: tempFilterCurrentMonth,
                          onChanged: (bool? value) {
                            setModalState(() {
                              tempFilterCurrentMonth = value ?? false;
                            });
                          },
                        ),
                        CheckboxListTile(
                          title: Text(previousMonth,
                              style: TextStyle(
                                  color: Theme.of(context).primaryColor)),
                          value: tempFilterPreviousMonth,
                          onChanged: (bool? value) {
                            setModalState(() {
                              tempFilterPreviousMonth = value ?? false;
                            });
                          },
                        ),
                        CheckboxListTile(
                          title: Text(twoMonthsAgo,
                              style: TextStyle(
                                  color: Theme.of(context).primaryColor)),
                          value: tempFilterTwoMonthsAgo,
                          onChanged: (bool? value) {
                            setModalState(() {
                              tempFilterTwoMonthsAgo = value ?? false;
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ExpansionTile(
                      initiallyExpanded: hasClosingDateFilters,
                      title: Text("Closing Date",
                          style:
                              TextStyle(color: Theme.of(context).primaryColor)),
                      iconColor: Theme.of(context).primaryColor,
                      children: [
                        CheckboxListTile(
                          title: Text(currentMonth,
                              style: TextStyle(
                                  color: Theme.of(context).primaryColor)),
                          value: tempFilterCurrentMonthClose,
                          onChanged: (bool? value) {
                            setModalState(() {
                              tempFilterCurrentMonthClose = value ?? false;
                            });
                          },
                        ),
                        CheckboxListTile(
                          title: Text(previousMonth,
                              style: TextStyle(
                                  color: Theme.of(context).primaryColor)),
                          value: tempFilterPreviousMonthClose,
                          onChanged: (bool? value) {
                            setModalState(() {
                              tempFilterPreviousMonthClose = value ?? false;
                            });
                          },
                        ),
                        CheckboxListTile(
                          title: Text(twoMonthsAgo,
                              style: TextStyle(
                                  color: Theme.of(context).primaryColor)),
                          value: tempFilterTwoMonthsAgoClose,
                          onChanged: (bool? value) {
                            setModalState(() {
                              tempFilterTwoMonthsAgoClose = value ?? false;
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          style: TextButton.styleFrom(
                            foregroundColor: Theme.of(context).primaryColor,
                          ),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () {
                            setState(() {
                              filterCurrentMonthClose =
                                  tempFilterCurrentMonthClose;
                              filterPreviousMonthClose =
                                  tempFilterPreviousMonthClose;
                              filterTwoMonthsAgoClose =
                                  tempFilterTwoMonthsAgoClose;

                              filterTodayActivities = tempFilterTodayActivities;
                              filterLateActivities = tempFilterLateActivities;
                              filterFutureActivities =
                                  tempFilterFutureActivities;

                              filterLost = tempFilterLost;

                              filterUnassigned = tempFilterUnassigned;
                              filterPartnerAssigned = tempFilterPartnerAssigned;
                              filterMyActivities = tempFilterMyActivities;

                              filterCurrentMonth = tempFilterCurrentMonth;
                              filterPreviousMonth = tempFilterPreviousMonth;
                              filterTwoMonthsAgo = tempFilterTwoMonthsAgo;

                              if (tempFilterUnassigned == true ||
                                  tempFilterPartnerAssigned == true ||
                                  tempFilterMyActivities == true) {
                                hasLeadFilters = true;
                              } else {
                                hasLeadFilters = false;
                              }

                              if (tempFilterLost == true) {
                                hasStageFilters = true;
                              } else {
                                hasStageFilters = false;
                              }

                              if (tempFilterTodayActivities ||
                                  tempFilterLateActivities ||
                                  tempFilterFutureActivities) {
                                hasActivityCategoryFilters = true;
                              } else {
                                hasActivityCategoryFilters = false;
                              }

                              if (tempFilterCurrentMonthClose == true ||
                                  tempFilterPreviousMonthClose == true ||
                                  tempFilterTwoMonthsAgoClose == true) {
                                hasClosingDateFilters = true;
                              } else {
                                hasClosingDateFilters = false;
                              }

                              if (tempFilterCurrentMonth == true ||
                                  tempFilterTwoMonthsAgo == true ||
                                  tempFilterPreviousMonth == true) {
                                hasCreationDateFilters = true;
                              } else {
                                hasCreationDateFilters = false;
                              }
                            });
                            final activityProvider =
                                Provider.of<ActivityDataProvider>(context,
                                    listen: false);

                            activityProvider.getActivityData(
                              searchText:
                                  activityProvider.searchController.text,
                              myActivities: filterMyActivities,
                              monthNowClose: filterCurrentMonthClose,
                              beforeMonthClose: filterPreviousMonthClose,
                              beforeTwoMonthClose: filterTwoMonthsAgoClose,
                              monthNow: filterCurrentMonth,
                              beforeMonth: filterPreviousMonth,
                              beforeTwoMonth: filterTwoMonthsAgo,
                              context: context,
                              dateFilters: hasCreationDateFilters,
                              dateFiltersClose: hasClosingDateFilters,
                              lateActivity: filterLateActivities,
                              todayActivity: filterTodayActivities,
                              futureActivity: filterFutureActivities,
                              unAssigned: filterUnassigned,
                              partnerAssigned: filterPartnerAssigned,
                              stageFilters: hasStageFilters,
                              lost: filterLost,
                              activityCategoryFilter:
                                  hasActivityCategoryFilters,
                            );

                            Navigator.pop(context);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme.of(context).primaryColor,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text('Apply',style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<ActivityDataProvider, OdooClientManager>(
        builder: (context, provider, clientprovider, child) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      return Scaffold(
        floatingActionButton: FloatingActionButton(
          backgroundColor: AppTheme.primaryColor,
          foregroundColor: Colors.white,
          elevation: 0,
          highlightElevation: 0,
          focusElevation: 0,
          hoverElevation: 0,
          disabledElevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          onPressed: () async {
            final opportunityProvider =
                Provider.of<OpportunityDataProvider>(context, listen: false);
            final stages = opportunityProvider.crmStages.isNotEmpty
                ? opportunityProvider.crmStages
                : await opportunityProvider.getCrmStages(context);

            if (stages.isEmpty) {
              if (context.mounted) {
                CustomSnackbar.showError(context, 'No pipeline stages found');
              }
              return;
            }

            if (context.mounted) {
              showDialog(
                context: context,
                builder: (context) => OpportunityLeadDialog(
                  label: "activity",
                  stageId: stages.first['id'] as int,
                ),
              );
            }
          },
          child: const Icon(
            Icons.add,
            color: Colors.white,
            size: 28,
          ),
        ),
        backgroundColor:
            isDark ? const Color(0xFF181A20) : const Color(0xFFF3F4F6),
        appBar: AppBar(
          automaticallyImplyLeading: false,
          centerTitle: false,
          titleSpacing: 16,
          elevation: 0,
          title: Text(
            'My Activities',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 22,
              color: isDark ? Colors.white : Colors.black,
            ),
          ),
          backgroundColor:
              isDark ? const Color(0xFF181A20) : const Color(0xFFF3F4F6),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: CustomSearchTextField(
                      readOnly: provider.isLoading,
                      controller: provider.searchController,
                      hintText: 'Search by activity name',
                      onFilterTap: () => showFilterBottomSheet(context),
                      onChanged: (query) {
                        provider.getActivityData(
                          searchText: query,
                          myActivities: filterMyActivities,
                          monthNowClose: filterCurrentMonthClose,
                          beforeMonthClose: filterPreviousMonthClose,
                          beforeTwoMonthClose: filterTwoMonthsAgoClose,
                          monthNow: filterCurrentMonth,
                          beforeMonth: filterPreviousMonth,
                          beforeTwoMonth: filterTwoMonthsAgo,
                          context: context,
                          dateFilters: hasCreationDateFilters,
                          dateFiltersClose: hasClosingDateFilters,
                          lateActivity: filterLateActivities,
                          todayActivity: filterTodayActivities,
                          futureActivity: filterFutureActivities,
                          unAssigned: filterUnassigned,
                          partnerAssigned: filterPartnerAssigned,
                          stageFilters: hasStageFilters,
                          lost: filterLost,
                          activityCategoryFilter: hasActivityCategoryFilters,
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildMyActivityViewSelector(context, provider),
                ],
              ),
            ),
            _buildTopPaginationBar(provider),
            Expanded(
              child: provider.isLoading && provider.activityData.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : _viewWidgets[provider.selectedViewIndex],
            ),
          ],
        ),
      );
    });
  }

  /// Builds the dropdown that switches between the list, kanban, graph, calendar and schedule views.
  Widget _buildMyActivityViewSelector(
      BuildContext context, ActivityDataProvider provider) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentView = provider.viewItems[provider.selectedViewIndex];

    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[900] : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark ? Colors.grey[700]! : Colors.grey[300]!,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF000000).withValues(alpha: 0.05),
            offset: const Offset(0, 2),
            blurRadius: 4,
          ),
        ],
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton2<int>(
          value: provider.selectedViewIndex,
          customButton: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                currentView['icon'],
                size: 18,
                color: Theme.of(context).primaryColor,
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.keyboard_arrow_down,
                size: 16,
                color: Colors.grey,
              ),
            ],
          ),
          items: provider.viewItems.asMap().entries.map((entry) {
            return DropdownMenuItem<int>(
              value: entry.key,
              child: Row(
                children: [
                  Icon(entry.value['icon'],
                      size: 20,
                      color: provider.selectedViewIndex == entry.key
                          ? Theme.of(context).primaryColor
                          : (isDark ? Colors.grey[400] : Colors.grey[600])),
                  const SizedBox(width: 12),
                  Text(
                    entry.value['label'],
                    style: TextStyle(
                      color: provider.selectedViewIndex == entry.key
                          ? Theme.of(context).primaryColor
                          : (isDark ? Colors.white : Colors.black87),
                      fontSize: 13,
                      fontWeight: provider.selectedViewIndex == entry.key
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          dropdownStyleData: DropdownStyleData(
            width: 150,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: isDark ? Colors.grey[900] : Colors.white,
            ),
            elevation: 8,
          ),
          onChanged: (index) {
            if (index != null) {
              provider.updateViewIndex(index);
            }
          },
        ),
      ),
    );
  }

  /// Builds the filter status pills and the pagination controls shown above the views.
  ///
  /// Returns an empty widget when nothing is loading and there are no records.
  Widget _buildTopPaginationBar(ActivityDataProvider provider) {
    if (!provider.isLoading &&
        provider.activityData.isEmpty &&
        provider.totalCount == 0) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 4, left: 16, right: 16),
      child: Row(
        children: [
          Expanded(
            child: FilterStatusPills(filterCount: _activeFilterCount),
          ),
          PaginationControls(
            rangeText:
                "${provider.startRecord}-${provider.endRecord} / ${provider.totalCount}",
            totalCount: provider.totalCount,
            hasPrevious: provider.hasPreviousPage,
            hasNext: provider.hasNextPage,
            onPrevious: () => _goToPreviousPage(provider),
            onNext: () => _goToNextPage(provider),
          ),
        ],
      ),
    );
  }

  /// Number of filter-sheet options that are currently switched on.
  int get _activeFilterCount => [
        filterMyActivities,
        filterUnassigned,
        filterPartnerAssigned,
        filterLost,
        filterLateActivities,
        filterTodayActivities,
        filterFutureActivities,
        filterCurrentMonth,
        filterPreviousMonth,
        filterTwoMonthsAgo,
        filterCurrentMonthClose,
        filterPreviousMonthClose,
        filterTwoMonthsAgoClose,
      ].where((isOn) => isOn).length;

  /// Loads the next page of activities with the current filters applied.
  Future<void> _goToNextPage(ActivityDataProvider provider) async {
    await provider.goToNextPage(
      context: context,
      myActivities: filterMyActivities,
      monthNowClose: filterCurrentMonthClose,
      beforeMonthClose: filterPreviousMonthClose,
      beforeTwoMonthClose: filterTwoMonthsAgoClose,
      monthNow: filterCurrentMonth,
      beforeMonth: filterPreviousMonth,
      beforeTwoMonth: filterTwoMonthsAgo,
      dateFilters: hasCreationDateFilters,
      dateFiltersClose: hasClosingDateFilters,
      lateActivity: filterLateActivities,
      todayActivity: filterTodayActivities,
      futureActivity: filterFutureActivities,
      unAssigned: filterUnassigned,
      partnerAssigned: filterPartnerAssigned,
      stageFilters: hasStageFilters,
      lost: filterLost,
      activityCategoryFilter: hasActivityCategoryFilters,
    );
  }

  /// Loads the previous page of activities with the current filters applied.
  Future<void> _goToPreviousPage(ActivityDataProvider provider) async {
    await provider.goToPreviousPage(
      context: context,
      myActivities: filterMyActivities,
      monthNowClose: filterCurrentMonthClose,
      beforeMonthClose: filterPreviousMonthClose,
      beforeTwoMonthClose: filterTwoMonthsAgoClose,
      monthNow: filterCurrentMonth,
      beforeMonth: filterPreviousMonth,
      beforeTwoMonth: filterTwoMonthsAgo,
      dateFilters: hasCreationDateFilters,
      dateFiltersClose: hasClosingDateFilters,
      lateActivity: filterLateActivities,
      todayActivity: filterTodayActivities,
      futureActivity: filterFutureActivities,
      unAssigned: filterUnassigned,
      partnerAssigned: filterPartnerAssigned,
      stageFilters: hasStageFilters,
      lost: filterLost,
      activityCategoryFilter: hasActivityCategoryFilters,
    );
  }
}
