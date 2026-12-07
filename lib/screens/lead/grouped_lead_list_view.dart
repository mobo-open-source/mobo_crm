import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobo_crm/global_methods/widgets/no_results_empty_state.dart';
import 'package:mobo_crm/global_methods/widgets/transition/page_transition.dart';
import 'package:mobo_crm/screens/lead/lead_main_screen.dart';
import 'package:mobo_crm/screens/lead/new_lead_form.dart';
import 'package:mobo_crm/screens/lead/providers/lead_data_provider.dart';
import 'package:mobo_crm/screens/lead/providers/lead_form_provider.dart';
import 'package:provider/provider.dart';
import '../../global_methods/widgets/shimmer/custom_shimmer.dart';
import '../../global_methods/widgets/group_by_dropdown.dart';
import '../../initilisation.dart';
import '../../utils/app_theme.dart';
import '../../utils/globals.dart';

/// Displays a grouped list view of Leads with expandable sections.
///
/// Features:
/// - Groups leads based on the current group-by option selected
/// - Shows expandable/collapsible group headers with total count & revenue
/// - Supports pull-to-refresh when [onRefresh] is provided
/// - Handles loading and empty states
/// - Navigates to the Lead form on item tap
///
/// Uses [LeadDataProvider] for:
/// - Grouped leads data
/// - Loading state
/// - Group expansion state
///
/// Params:
/// - [onRefresh]: Optional callback to refresh the lead list (pull-to-refresh)
class GroupedLeadListView extends StatefulWidget {
  final Future<void> Function()? onRefresh;

  const GroupedLeadListView({super.key, this.onRefresh});

  @override
  State<GroupedLeadListView> createState() => _GroupedLeadListViewState();
}

/// State for [GroupedLeadListView]: renders the grouped leads from [LeadDataProvider] with pull-to-refresh and loading/empty states.
class _GroupedLeadListViewState extends State<GroupedLeadListView> {
  @override
  Widget build(BuildContext context) {
    return Consumer2<LeadDataProvider, OdooClientManager>(
      builder: (context, provider, odooInitProvider, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        Widget content;

        // isBusy, not isLoading: a search runs without a loading state so the
        // field stays usable, and the empty placeholder must not stand in for
        // data that has not arrived yet.
        if (provider.isBusy) {
          content = const _GroupedLeadShimmer();
        } else if (provider.groupedLeads.isEmpty) {
          content = ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              NoResultsEmptyState(
                emptyTitle: 'No Leads Found',
                showClearFilters:
                    provider.searchController.text.trim().isNotEmpty ||
                        provider.selectedFilters.isNotEmpty ||
                        provider.currentGroupBy != GroupByOption.none,
                onClearFilters: () => context
                    .findAncestorStateOfType<LeadMainScreenState>()
                    ?.clearFiltersGroupingAndSearch(),
              ),
            ],
          );
        } else {
          content = Column(
            children: [
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(
                      16, 4, 16, AppSpacing.fabClearance),
                  itemCount: provider.groupedLeads.length,
                  itemBuilder: (context, index) {
                    final groupKey =
                        provider.groupedLeads.keys.elementAt(index);
                    final groupLeads = provider.groupedLeads[groupKey]!;
                    final isExpanded =
                        provider.groupExpansionState[groupKey] ?? true;
                    final groupRevenue = provider.getGroupRevenue(groupLeads);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        // grey[900], not the cards' grey[850], so the lead
                        // cards nested inside stay visible in dark mode.
                        color: isDark ? Colors.grey[900] : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            blurRadius: 16,
                            spreadRadius: 2,
                            offset: const Offset(0, 6),
                            color: Colors.black.withValues(alpha: 0.08),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Column(
                          children: [
                            GroupByHeader(
                              isLead: true,
                              isQuotation: false,
                              groupName: groupKey,
                              itemCount: groupLeads.length,
                              totalRevenue: groupRevenue,
                              currencySymbol: '\$',
                              isExpanded: isExpanded,
                              onToggle: () =>
                                  provider.toggleGroupExpansion(groupKey),
                              groupByOption: provider.currentGroupBy,
                              wrapInContainer: false,
                            ),
                            if (isExpanded) ...[
                              Divider(
                                height: 1,
                                thickness: 1,
                                color:
                                    isDark ? Colors.grey[700] : Colors.grey[200],
                              ),
                              Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Column(
                                  children: [
                                    for (var i = 0; i < groupLeads.length; i++)
                                      Padding(
                                        padding: EdgeInsets.only(
                                          bottom: i == groupLeads.length - 1
                                              ? 0
                                              : 8,
                                        ),
                                        child: _buildLeadTile(
                                            context, groupLeads[i]),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        }

        if (widget.onRefresh != null) {
          return RefreshIndicator(
            color: Theme.of(context).primaryColor,
            backgroundColor: isDark ? Colors.grey[850] : Colors.white,
            onRefresh: widget.onRefresh!,
            child: content,
          );
        }

        return content;
      },
    );
  }

  /// Builds a single lead list tile inside a grouped section.
  ///
  /// Displays:
  /// - Priority avatar with lead initials
  /// - Lead name
  /// - Contact details (partner, email, phone)
  /// - Stage badge
  /// - Expected revenue (if available)
  /// - Probability and created date
  ///
  /// On tap:
  /// - Clears existing form state
  /// - Navigates to the Lead edit screen
  Widget _buildLeadTile(BuildContext context, Map<dynamic, dynamic> lead) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: () {
        final leadFormProvider =
            Provider.of<LeadFormProvider>(context, listen: false);
        leadFormProvider.clearAll('lead');
        Navigator.push(
          context,
          SlidingPageTransitionRL(
            page: NewLeadForm(
              lead: lead,
              type: 'lead',
            ),
          ),
        ).then((result) {
          // The form pops `true` once it saved or created something, so the
          // grouped list reloads with the record's new values.
          if (result == true) {
            widget.onRefresh?.call();
          }
        });
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? Colors.grey[850] : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: isDark ? Colors.grey[700]! : Colors.grey[200]!,
              width: 0.5),
        ),
        child: Padding(
          padding:
              const EdgeInsets.only(left: 14, top: 14, bottom: 14, right: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          lead['name']?.toString() ?? 'Unnamed Lead',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppStyle.primaryColor,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (lead['partner_name'] != null) ...[
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              lead['partner_name'],
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark ? Colors.grey[400] : Colors.black54,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        if (lead['email_from'] != null) ...[
                          Padding(
                            padding: const EdgeInsets.only(top: 4.0),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    lead['email_from'],
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: isDark ? Colors.grey[400] : Colors.black54,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (lead['phone'] != null) ...[
                          Padding(
                            padding: const EdgeInsets.only(top: 4.0),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    lead['phone'],
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: isDark ? Colors.grey[400] : Colors.black54,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (lead['expected_revenue'] != null &&
                            lead['expected_revenue'] > 0) ...[
                          const SizedBox(height: 4),
                          Text(
                            '\$${NumberFormat('#,##0.00').format(lead['expected_revenue'])}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: StatusColors.statusGreen,
                            ),
                          ),
                        ],
                        if (lead['probability'] != null) ...[
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Probability',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: isDark ? Colors.grey[400] : Colors.black54,
                                ),
                              ),
                              Text(
                                '${lead['probability']}%',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: isDark ? Colors.grey[400] : Colors.black54,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (lead['create_date'] != null) ...[
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Created Date',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: isDark ? Colors.grey[400] : Colors.black54,
                                ),
                              ),
                              Text(
                                _formatDate(lead['create_date']),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: isDark ? Colors.grey[400] : Colors.black54,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          )
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Formats a backend date string into a readable UI format.
  ///
  /// Converts:
  /// - ISO string → `MMM dd, yyyy`
  ///
  /// Returns empty string if parsing fails or value is null.
  String _formatDate(dynamic dateString) {
    if (dateString == null) return '';
    try {
      final date = DateTime.parse(dateString.toString());
      return DateFormat('MMM dd, yyyy').format(date);
    } catch (e) {
      return '';
    }
  }
}

/// Skeleton shown while grouped leads are loading or a search is in flight.
/// Mirrors the real grouped card so the list does not jump when data lands.
class _GroupedLeadShimmer extends StatelessWidget {
  const _GroupedLeadShimmer();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      itemCount: 3,
      itemBuilder: (context, index) {
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: isDark ? Colors.grey[900] : Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                blurRadius: 16,
                spreadRadius: 2,
                offset: const Offset(0, 6),
                color: Colors.black.withValues(alpha: 0.08),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ThemedShimmer(
                  child: Row(
                    children: [
                      Container(
                        width: 120,
                        height: 16,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        width: 60,
                        height: 20,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const QuotationListTileShimmer(),
                const QuotationListTileShimmer(),
              ],
            ),
          ),
        );
      },
    );
  }
}
