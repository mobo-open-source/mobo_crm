import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobo_crm/global_methods/widgets/group_by_dropdown.dart';
import 'package:mobo_crm/global_methods/widgets/no_results_empty_state.dart';
import 'package:mobo_crm/global_methods/widgets/shimmer/custom_shimmer.dart';
import 'package:mobo_crm/global_methods/widgets/transition/page_transition.dart';
import 'package:mobo_crm/screens/quotation/provider/quotation_view_provider.dart';
import 'package:mobo_crm/screens/quotation/quotation_main_screen.dart';
import 'package:mobo_crm/screens/quotation/provider/quotation_form_provider.dart';
import 'package:mobo_crm/screens/quotation/new_quotation_form.dart';
import 'package:mobo_crm/initilisation.dart';
import 'package:provider/provider.dart';

import '../../utils/globals.dart';
import '../../utils/app_theme.dart';

/// Displays a grouped list of quotations with expandable group headers.
///
/// Features:
/// - Shimmer loading while data is fetching
/// - One page of groups at a time (the pagination itself sits in the
///   quotation screen's toolbar)
/// - Expand/collapse per group
/// - Tappable quotation cards opening detailed view
class GroupedQuotationListView extends StatefulWidget {
  /// Pull-to-refresh callback; when `null` the list is not wrapped in a refresh
  /// indicator.
  final Future<void> Function()? onRefresh;

  const GroupedQuotationListView({super.key, this.onRefresh});

  @override
  State<GroupedQuotationListView> createState() =>
      _GroupedQuotationListViewState();
}

/// State for [GroupedQuotationListView]; builds the grouped, paginated card
/// list from [QuotationViewProvider].
class _GroupedQuotationListViewState extends State<GroupedQuotationListView> {
  @override
  Widget build(BuildContext context) {
    return Consumer2<QuotationViewProvider, OdooClientManager>(
      builder: (context, provider, odooInitProvider, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        Widget content;

        // isBusy, not isLoading: a search runs without a loading state so the
        // field stays usable, and the empty placeholder must not stand in for
        // data that has not arrived yet.
        if (provider.isBusy) {
          content = _buildShimmerList();
        } else if (provider.groupedQuotations.isEmpty) {
          content = ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              NoResultsEmptyState(
                emptyTitle: 'No Quotations Found',
                showClearFilters: isQuotationListNarrowed(provider),
                onClearFilters: () => context
                    .findAncestorStateOfType<QuotationMainScreenState>()
                    ?.clearAllFilters(),
              ),
            ],
          );
        } else {
          final allGroupKeys = provider.groupedQuotations.keys.toList();
          final startIndex = provider.currentPage * provider.limit;
          final endIndex =
              (startIndex + provider.limit).clamp(0, allGroupKeys.length);
          final paginatedGroupKeys = allGroupKeys.sublist(
            startIndex.clamp(0, allGroupKeys.length),
            endIndex,
          );

          content = Column(
            children: [
              Expanded(
                child: ListView.builder(
                  padding: AppSpacing.listPadding,
                  itemCount: paginatedGroupKeys.length,
                  itemBuilder: (context, index) {
                    final groupKey = paginatedGroupKeys[index];
                    final groupQuotations =
                        provider.groupedQuotations[groupKey]!;
                    final isExpanded =
                        provider.groupExpansionState[groupKey] ?? true;
                    final groupRevenue =
                        provider.getGroupRevenue(groupQuotations);

                    // The shell is a shade darker than the grey[850] cards
                    // nested in it, so they stay visible in dark mode.
                    return Container(
                      margin: const EdgeInsets.only(bottom: AppSpacing.cardGap),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.grey[900] : Colors.white,
                        borderRadius: BorderRadius.circular(AppRadius.md),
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
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: Column(
                          children: [
                            GroupByHeader(
                              isLead: false,
                              isQuotation: true,
                              groupName: groupKey,
                              itemCount: groupQuotations.length,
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
                                color: isDark ? Colors.grey[700] : Colors.grey[200],
                              ),
                              Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Column(
                                  children: groupQuotations
                                      .map((quotation) => _buildQuotationCard(
                                          context, quotation, provider))
                                      .toList(),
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
            backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
            onRefresh: widget.onRefresh!,
            child: content,
          );
        }

        return content;
      },
    );
  }

  /// Builds the list of skeleton cards shown while quotations are loading.
  Widget _buildShimmerList() {
    return ListView.builder(
      itemCount: 10,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      itemBuilder: (context, index) => const QuotationListTileShimmer(),
    );
  }

  /// Builds the tappable card of one [quotation] row.
  ///
  /// Tapping it loads the order into [QuotationFormProvider] and opens
  /// [NewQuotationForm] for it.
  Widget _buildQuotationCard(BuildContext context,
      Map<dynamic, dynamic> quotation, QuotationViewProvider provider) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: () {
        final formProvider =
            Provider.of<QuotationFormProvider>(context, listen: false);
        final clientProvider =
            Provider.of<OdooClientManager>(context, listen: false);

        formProvider.fetchAndReplaceOrderLines(
          loading: true,
          isQuoteBuilder: false,
          quotation['id'],
          clientProvider.client!,
          clientProvider.currentsession!,
          formProvider.productlinedata,
          context,
          currentCountryId: clientProvider.countryId,
        );

        Navigator.push(
          context,
          SlidingPageTransitionRL(
            page: NewQuotationForm(
              leadid: quotation['opportunity_id'] == false
                  ? null
                  : quotation['opportunity_id'],
              ordersaleid: quotation['id'],
            ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: isDark ? Colors.grey[850] : Colors.white,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: isDark ? Colors.grey[700]! : Colors.grey[200]!,
            width: 0.5,
          ),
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
                          quotation['name']?.toString() ?? 'Unnamed Quotation',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppStyle.primaryColor,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (quotation['partner_id'] is List &&
                            quotation['partner_id'].length > 1)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              quotation['partner_id'][1],
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark ? Colors.white60 : Colors.black54,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                    ),
                  ),
                  _buildStatusBadge(quotation, isDark),
                ],
              ),
              if (quotation['date_order'] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Row(
                    children: [
                      Text(
                        _formatDate(quotation['date_order']),
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? Colors.white60 : Colors.black54,
                        ),
                      ),
                      if (quotation['validity_date'] != null) ...[
                        Flexible(
                          child: Text(
                            _formatDate(quotation['validity_date']),
                            style: TextStyle(
                              fontSize: 13,
                              color: isDark ? Colors.white60 : Colors.black54,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Total Amount',
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? Colors.white60 : Colors.black54,
                    ),
                  ),
                  Text(
                    _formatCurrency(quotation['amount_total'],
                        quotation['currency_id'], provider),
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? Colors.white60 : Colors.black54,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds the coloured state badge for [quotation] from its `state` field.
  Widget _buildStatusBadge(Map<dynamic, dynamic> quotation, bool isDark) {
    final statusColor = StatusColors.getStatusColor(quotation['state']?.toString());
    return StatusColors.buildStatusBadge(
      _getStateLabel(quotation['state']),
      statusColor,
      isDark: isDark,
    );
  }

  /// Maps a `sale.order` `state` value to the label shown in the UI, or
  /// `Unknown` for unrecognised values.
  String _getStateLabel(dynamic state) {
    switch (state?.toString()) {
      case 'draft':
        return 'Draft';
      case 'sent':
        return 'Quotation Sent';
      case 'sale':
        return 'Sales Order';
      case 'done':
        return 'Locked';
      case 'cancel':
        return 'Cancelled';
      default:
        return 'Unknown';
    }
  }

  /// Formats [amount] with thousands separators and the symbol of [currencyId]
  /// (`[id, name]` pair) looked up in the provider's symbol map.
  /// Falls back to `$` when the currency is unknown and to `$0.00` when
  /// [amount] is `null`.
  String _formatCurrency(
      dynamic amount, dynamic currencyId, QuotationViewProvider provider) {
    if (amount == null) return '\$0.00';

    String symbol = '\$';
    if (currencyId is List && currencyId.isNotEmpty) {
      final currencyIdInt = currencyId[0] as int?;
      if (currencyIdInt != null &&
          provider.currencySymbolMap.containsKey(currencyIdInt)) {
        symbol = provider.currencySymbolMap[currencyIdInt]!;
      }
    }

    return '$symbol${NumberFormat('#,##0.00').format(amount)}';
  }

  /// Formats an ISO date string as `MMM dd, yyyy`, returning an empty string
  /// for `null` or unparseable input.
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
