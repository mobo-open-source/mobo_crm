import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lottie/lottie.dart';
import 'package:mobo_crm/core/colors/app_colors.dart';
import 'package:mobo_crm/utils/app_theme.dart';

/// A table-style activity data grid with horizontal scroll.
///
/// Displays CRM activities in a bordered card table with:
/// - Fixed-width name column
/// - Fixed-width activity type columns with date pill badges
/// - Horizontal scrolling for overflow
/// - Divider rows between items
class ActivityDataGrid extends StatelessWidget {
  final List<Map<dynamic, dynamic>> data;
  final List<String> activityTypes;
  final Map<String, Color> activityColors;
  final String label;
  final Widget Function(Map<String, dynamic>) itemBuilder;

  /// Width of the leading column holding the row number and the record cell built by `itemBuilder`.
  static const double _nameColWidth = 168.0;

  /// The row number's slot at the start of the name column, under "No.".
  static const double _numberWidth = 30.0;

  /// The narrowest an activity column gets; a longer heading widens its
  /// column instead of running into the next one.
  static const double _minActivityColWidth = 100.0;

  /// Room either side of an activity heading, so it never touches the column
  /// edge or the table's border.
  static const double _activityColPadding = 12.0;
  /// Height of every data row in the grid.
  static const double _rowHeight = 72.0;

  /// Text style for the column headings (name column and activity types).
  static const TextStyle _headerStyle = TextStyle(
    fontWeight: FontWeight.w800,
    fontSize: 15,
  );

  const ActivityDataGrid({
    super.key,
    required this.data,
    required this.activityTypes,
    required this.activityColors,
    required this.label,
    required this.itemBuilder,
  });

  /// Builds a vertically centred Lottie animation with a title, optional subtitle and optional action button.
  ///
  /// Used for the empty state. The content scrolls with [AlwaysScrollableScrollPhysics] so pull-to-refresh still works
  /// when the list is empty.
  Widget _buildCenteredLottie({
    required String lottie,
    required String title,
    String? subtitle,
    Widget? button,
    required bool isDark,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Lottie.asset(lottie, width: 260),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 14,
                        color: isDark ? Colors.white60 : Colors.black54,
                      ),
                    ),
                  ],
                  if (button != null) ...[const SizedBox(height: 12), button],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final filteredData = data.where((item) {
      final deadline = item['activity_date_deadline'];
      return deadline != false &&
          deadline != null &&
          deadline.toString().isNotEmpty;
    }).toList();

    if (filteredData.isEmpty) {
      return _buildCenteredLottie(
        lottie: 'assets/empty_ghost.json',
        title: 'No activities scheduled',
        isDark: isDark,
      );
    }

    final textScaler = MediaQuery.textScalerOf(context);
    final columnWidths = {
      for (final activity in activityTypes)
        activity: _activityColumnWidth(activity, textScaler),
    };
    final totalWidth = _nameColWidth +
        columnWidths.values.fold<double>(0, (sum, w) => sum + w) +
        2;

    // The side insets sit inside the horizontal scroll, so a swipe moves the
    // table edge to edge instead of clipping it 16px in from the screen.
    // The bottom clears the floating add button.
    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      padding: const EdgeInsets.only(top: 12, bottom: AppSpacing.fabClearance),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Container(
          width: totalWidth,
          decoration: BoxDecoration(
            color: isDark ? Colors.grey[900] : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isDark ? Colors.grey[700]! : const Color(0xFFE0E0E0),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildHeaderRow(isDark, columnWidths),
                ListView.separated(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filteredData.length,
                  separatorBuilder: (_, __) => Divider(
                    height: 1,
                    thickness: 1,
                    color: isDark
                        ? Colors.grey[700]
                        : const Color(0xFFEEEEEE),
                  ),
                  itemBuilder: (context, index) {
                    return _buildDataRow(context, filteredData[index],
                        index + 1, isDark, columnWidths);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The heading's own width plus [_activityColPadding] either side, and never
  /// under [_minActivityColWidth].
  double _activityColumnWidth(String heading, TextScaler textScaler) {
    final painter = TextPainter(
      text: TextSpan(text: heading, style: _headerStyle),
      maxLines: 1,
      textDirection: ui.TextDirection.ltr,
      textScaler: textScaler,
    )..layout();
    final width = painter.width.ceilToDouble() + _activityColPadding * 2;
    painter.dispose();
    return width < _minActivityColWidth ? _minActivityColWidth : width;
  }

  /// Builds the fixed-height heading row: the "No."/name column followed by one cell per activity type,
  /// each sized from [columnWidths].
  Widget _buildHeaderRow(bool isDark, Map<String, double> columnWidths) {
    final headerStyle = _headerStyle.copyWith(
      color: isDark ? Colors.grey[200] : Colors.black,
    );
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF8F8F8),
        border: Border(
          bottom: BorderSide(
            color: isDark ? Colors.grey[700]! : const Color(0xFFE0E0E0),
          ),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: _nameColWidth,
            padding: const EdgeInsets.only(left: 12, right: 12),
            child: Row(
              children: [
                SizedBox(
                  width: _numberWidth,
                  child: Text('No.', style: headerStyle, maxLines: 1),
                ),
                Expanded(
                  child: Text(
                    label == 'quotation' ? 'Product' : 'Name',
                    style: headerStyle,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          ...activityTypes.map(
            (activity) => Container(
              width: columnWidths[activity],
              alignment: Alignment.center,
              padding:
                  const EdgeInsets.symmetric(horizontal: _activityColPadding),
              child: Text(
                activity,
                style: headerStyle,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Builds one grid row for [item], numbered [rowNumber].
  ///
  /// Reads the stage, name and revenue fields according to [label] (`lead` or `quotation`) and passes them to `itemBuilder`
  /// for the name cell. A deadline badge appears only in the column of the record's own activity type; other columns show a dash.
  /// [columnWidths] maps each activity type to its column width.
  Widget _buildDataRow(
    BuildContext context,
    Map<dynamic, dynamic> item,
    int rowNumber,
    bool isDark,
    Map<String, double> columnWidths,
  ) {
    String stage = "Unknown";
    double expectedRevenue = 0.0;
    String name = "Unknown";
    String partnerName = "";

    if (label == "lead") {
      stage = item['stage_id'] is List
          ? item['stage_id'][1] ?? 'Unknown'
          : 'Unknown';
      expectedRevenue = (item['expected_revenue'] ?? 0.0).toDouble();
      name = item['name'] ?? 'Unknown';
    } else if (label == "quotation") {
      stage = item['state'] ?? 'Unknown';
      expectedRevenue = (item['amount_total'] ?? 0.0).toDouble();
      partnerName = item['partner_id'] is List
          ? item['partner_id'][1] ?? 'Unknown'
          : 'Unknown';
      name = partnerName;
    }

    final nameCellValue = {
      'partner': partnerName,
      'id': item['id'],
      'name': name,
      'user_id': item['user_id'] is List ? item['user_id'][0] : null,
      'stage': stage,
      'expected_revenue': expectedRevenue,
    };

    Map<String, dynamic>? activityData;
    String? matchedType;
    if (item['activity_type_id'] is List) {
      final actType = item['activity_type_id'][1] as String?;
      if (actType != null && activityTypes.contains(actType)) {
        matchedType = actType;
        activityData = {
          'date': item['activity_date_deadline'] ?? 'No Date',
          'state': item['activity_state'] ?? 'unknown',
          'user': item['activity_user_id'] is List
              ? item['activity_user_id'][0]
              : null,
        };
      }
    }

    return SizedBox(
      height: _rowHeight,
      child: Row(
        children: [
          SizedBox(
            width: _nameColWidth,
            child: Padding(
              padding: const EdgeInsets.only(left: 12, right: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: _numberWidth,
                    child: Text(
                      '$rowNumber.',
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                  ),
                  Expanded(child: itemBuilder(nameCellValue)),
                ],
              ),
            ),
          ),
          ...activityTypes.map((activity) {
            final hasActivity = matchedType == activity && activityData != null;

            return SizedBox(
              width: columnWidths[activity],
              child: Center(
                child: hasActivity
                    ? _buildActivityBadge(
                        activityData['date'].toString(),
                      )
                    : Text(
                        '–',
                        style: TextStyle(
                          fontSize: 14,
                          color: isDark ? Colors.grey[600] : Colors.grey[400],
                        ),
                      ),
              ),
            );
          }),
        ],
      ),
    );
  }

  /// Builds the primary-coloured pill that shows [date] formatted as `dd/MM/yy`.
  Widget _buildActivityBadge(String date) {
    final formattedDate = _formatDate(date);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        formattedDate,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  /// Formats an ISO date string as `dd/MM/yy`, or returns `Invalid` when [date] cannot be parsed.
  String _formatDate(String date) {
    try {
      final parsed = DateTime.parse(date);
      return DateFormat('dd/MM/yy').format(parsed);
    } catch (_) {
      return 'Invalid';
    }
  }
}
