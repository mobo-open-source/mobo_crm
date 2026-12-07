import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../utils/app_theme.dart';

/// A customizable calendar view widget that displays activities by date.
///
/// [eventsData] should contain a list of maps where each map represents
/// an activity. Each activity must include:
/// - `activity_date_deadline` → String date in ISO format (yyyy-MM-dd)
/// - `name` → Activity title
///
/// Features:
/// - Month navigation (previous/next)
/// - Month & Year picker dialog
/// - Highlight for today's date
/// - Highlight for selected date
/// - Dot indicator for days containing activities
/// - Activity list display for selected date
///
/// The widget adapts automatically to light and dark themes.
class MyCalendarView extends StatefulWidget {
  /// List of activity records grouped by date.
  ///
  /// Each map should contain:
  /// - `activity_date_deadline` (String)
  /// - `name` (String)
  final List<Map<dynamic, dynamic>> eventsData;

  const MyCalendarView({super.key, required this.eventsData});

  @override
  State<MyCalendarView> createState() => _MyCalendarViewState();
}

/// State class for [MyCalendarView].
///
/// Manages:
/// - Currently displayed month
/// - Selected date
/// - Month/year picker dialog
/// - Activity grouping logic
/// - Month grid (TableCalendar) styling
class _MyCalendarViewState extends State<MyCalendarView> {
  /// First day of the month currently shown in the grid.
  late DateTime _displayMonth;
  /// Day the user tapped, or null when no day is selected (cleared on every month change).
  DateTime? _selectedDate;
  /// English month names shown in the month/year picker.
  final List<String> months = [
    "January",
    "February",
    "March",
    "April",
    "May",
    "June",
    "July",
    "August",
    "September",
    "October",
    "November",
    "December",
  ];

  /// Generates a list of years centered around the current year.
  ///
  /// Returns a list of 21 years:
  /// (currentYear - 10) to (currentYear + 10)
  List<int> get yearList {
    final currentYear = DateTime.now().year;
    return List.generate(21, (index) => currentYear - 10 + index);
  }

  @override
  void initState() {
    super.initState();
    _displayMonth = DateTime.now();
  }

  /// Groups events by their exact calendar day.
  ///
  /// Converts `activity_date_deadline` strings into DateTime
  /// and normalizes them to year-month-day (without time).
  ///
  /// Returns:
  /// `Map<DateTime, List<Map<dynamic, dynamic>>>`
  ///
  /// Each key represents a single day.
  Map<DateTime, List<Map<dynamic, dynamic>>> get _eventsByDay {
    final map = <DateTime, List<Map<dynamic, dynamic>>>{};
    for (final event in widget.eventsData) {
      final dateStr = event['activity_date_deadline']?.toString();
      if (dateStr == null || dateStr.isEmpty) continue;

      final date = DateTime.tryParse(dateStr);
      if (date == null) continue;

      final dayKey = DateTime(date.year, date.month, date.day);
      map.putIfAbsent(dayKey, () => []).add(event);
    }
    return map;
  }

  /// Navigates to the previous month.
  ///
  /// Also clears any selected date.
  void _previousMonth() {
    setState(() {
      _displayMonth = DateTime(_displayMonth.year, _displayMonth.month - 1);
      _selectedDate = null;
    });
  }

  /// Navigates to the next month.
  ///
  /// Also clears any selected date.
  void _nextMonth() {
    setState(() {
      _displayMonth = DateTime(_displayMonth.year, _displayMonth.month + 1);
      _selectedDate = null;
    });
  }

  /// Opens a dialog allowing the user to select
  /// a specific month and year.
  ///
  /// Updates [_displayMonth] when confirmed.
  /// Resets the selected date after change.
  Future<void> _showMonthYearPicker() async {
    int tempYear = _displayMonth.year;
    int tempMonthIndex = _displayMonth.month - 1;

    final isDark = Theme.of(context).brightness == Brightness.dark;

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: isDark ? const Color(0xFF2A2A2A) : Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              title: Text(
                "Select Month & Year",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              content: SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 20,
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isDark ? Colors.grey[700]! : Colors.grey[300]!,
                          width: 1,
                        ),
                        color: isDark
                            ? const Color(0xFF333333)
                            : const Color(0xFFF2F4F6),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton2<String>(
                          value: months[tempMonthIndex],
                          isExpanded: true,
                          dropdownStyleData: DropdownStyleData(
                            maxHeight: 200,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isDark ? Colors.grey[700]! : Colors.grey[400]!,
                                width: 1,
                              ),
                              color: isDark
                                  ? const Color(0xFF444444)
                                  : Colors.white,
                            ),
                          ),
                          iconStyleData: IconStyleData(
                            icon: Icon(Icons.keyboard_arrow_down,
                                color:
                                    isDark ? Colors.white70 : Colors.black54),
                          ),
                          items: months
                              .map((m) =>
                                  DropdownMenuItem(value: m, child: Text(m)))
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() {
                                tempMonthIndex = months.indexOf(val);
                              });
                            }
                          },
                          buttonStyleData: ButtonStyleData(
                            height: 42,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isDark ? Colors.grey[700]! : Colors.grey[300]!,
                          width: 1,
                        ),
                        color: isDark
                            ? const Color(0xFF333333)
                            : const Color(0xFFF2F4F6),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton2<int>(
                          value: tempYear,
                          isExpanded: true,
                          dropdownStyleData: DropdownStyleData(
                            maxHeight: 200,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isDark ? Colors.grey[700]! : Colors.grey[400]!,
                                width: 1,
                              ),
                              color: isDark
                                  ? const Color(0xFF444444)
                                  : Colors.white,
                            ),
                          ),
                          iconStyleData: IconStyleData(
                            icon: Icon(Icons.keyboard_arrow_down,
                                color:
                                    isDark ? Colors.white70 : Colors.black54),
                          ),
                          items: yearList
                              .map((y) => DropdownMenuItem(
                                  value: y, child: Text(y.toString())))
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() {
                                tempYear = val;
                              });
                            }
                          },
                          buttonStyleData: ButtonStyleData(
                            height: 42,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text('Cancel',
                      style: TextStyle(color: isDark ? Colors.white70 : null)),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _displayMonth = DateTime(tempYear, tempMonthIndex + 1);
                      _selectedDate = null;
                    });
                    Navigator.pop(dialogContext);
                  },
                  child: const Text('OK'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Events of [day], for the grid's dots.
  List<Map<dynamic, dynamic>> _eventsFor(
    Map<DateTime, List<Map<dynamic, dynamic>>> eventsByDay,
    DateTime day,
  ) =>
      eventsByDay[DateTime(day.year, day.month, day.day)] ?? const [];

  /// Previous / month / next row at the top of the card, as in mobo Events:
  /// the arrows and the month are one family of Mobo-filled buttons. Tapping
  /// the month opens the month & year picker.
  Widget _monthNav(bool isDark) {
    Widget arrow(IconData icon, String tooltip, VoidCallback onTap) => Material(
          color: AppTheme.primaryColor,
          borderRadius: BorderRadius.circular(AppRadius.md),
          clipBehavior: Clip.antiAlias,
          child: IconButton(
            tooltip: tooltip,
            color: Colors.white,
            icon: Icon(icon),
            onPressed: onTap,
          ),
        );

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          arrow(Icons.chevron_left, 'Previous month', _previousMonth),
          const SizedBox(width: 10),
          Expanded(
            child: Material(
              color: AppTheme.primaryColor,
              borderRadius: BorderRadius.circular(AppRadius.md),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _showMonthYearPicker,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  child: Center(
                    child: Text(
                      DateFormat('MMMM yyyy').format(_displayMonth),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          arrow(Icons.chevron_right, 'Next month', _nextMonth),
        ],
      ),
    );
  }

  /// The day-name strip above the grid: a pale Mobo band with the names in
  /// Mobo (white on a faint wash in dark mode).
  Widget _weekdayStrip(bool isDark) {
    final style = TextStyle(
      color: isDark ? Colors.white : AppTheme.primaryColor,
      fontSize: 12,
      fontWeight: FontWeight.w500,
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 10),
      color: isDark
          ? Colors.white.withValues(alpha: 0.12)
          : AppTheme.primaryTint,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for (final day in const [
            'SUN',
            'MON',
            'TUE',
            'WED',
            'THU',
            'FRI',
            'SAT',
          ])
            Text(day, style: style),
        ],
      ),
    );
  }

  /// The grid card: month row, day-name strip and the month itself.
  Widget _calendarCard(
    bool isDark,
    Map<DateTime, List<Map<dynamic, dynamic>>> eventsByDay,
  ) {
    final dayColor = isDark ? Colors.white : Colors.black;
    final dayStyle = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: dayColor,
    );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppTheme.surface(isDark),
        borderRadius: BorderRadius.circular(AppRadius.md),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        children: [
          _monthNav(isDark),
          _weekdayStrip(isDark),
          TableCalendar<Map<dynamic, dynamic>>(
            headerVisible: false,
            daysOfWeekVisible: false,
            rowHeight: 52,
            // Month swipes only, so a vertical drag on the grid still scrolls
            // the page (and pulls to refresh).
            availableGestures: AvailableGestures.horizontalSwipe,
            firstDay: DateTime(2000),
            lastDay: DateTime(2100, 12, 31),
            focusedDay: _displayMonth,
            selectedDayPredicate: (day) =>
                _selectedDate != null && isSameDay(_selectedDate, day),
            eventLoader: (day) => _eventsFor(eventsByDay, day),
            onDaySelected: (selectedDay, focusedDay) {
              setState(() {
                _selectedDate = DateTime(
                    selectedDay.year, selectedDay.month, selectedDay.day);
                _displayMonth = focusedDay;
              });
            },
            onPageChanged: (focusedDay) {
              setState(() {
                _displayMonth = focusedDay;
                _selectedDate = null;
              });
            },
            calendarStyle: CalendarStyle(
              outsideDaysVisible: false,
              cellMargin: const EdgeInsets.all(6),
              defaultTextStyle: dayStyle,
              weekendTextStyle: dayStyle,
              markerDecoration: const BoxDecoration(
                color: StatusColors.statusGreen,
                shape: BoxShape.circle,
              ),
              markerSize: 6,
            ),
            calendarBuilders: CalendarBuilders(
              todayBuilder: (context, day, focusedDay) => Container(
                margin: const EdgeInsets.all(6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isDark
                      ? AppTheme.primaryColor.withValues(alpha: 0.18)
                      : const Color(0xFFF6DCDC),
                  shape: BoxShape.circle,
                ),
                child: Text('${day.day}', style: dayStyle),
              ),
              selectedBuilder: (context, day, focusedDay) => Center(
                child: Container(
                  height: 40,
                  width: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppTheme.primaryColor, width: 2),
                  ),
                  child: Text('${day.day}', style: dayStyle),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  /// One record due on the selected day, as mobo Events lists a day's slots.
  Widget _dayTile(Map<dynamic, dynamic> event, bool isDark) {
    final title = event['name']?.toString() ?? 'Activity';
    String? detail;
    final summary = event['activity_summary'];
    final type = event['activity_type_id'];
    final stage = event['stage_id'];
    if (summary is String && summary.isNotEmpty) {
      detail = summary;
    } else if (type is List && type.length > 1) {
      detail = type[1]?.toString();
    } else if (stage is List && stage.length > 1) {
      detail = stage[1]?.toString();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: AppSpacing.cardGap),
      decoration: AppTheme.flatCardDecoration(isDark),
      child: Row(
        children: [
          Icon(
            HugeIcons.strokeRoundedCalendar03,
            size: 24,
            color: AppTheme.valueColor(isDark),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.valueColor(isDark),
                  ),
                ),
                if (detail != null && detail.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.secondaryLabelColor(isDark),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The selected day's heading and its records, or a hint to pick a day.
  List<Widget> _dayList(
    bool isDark,
    List<Map<dynamic, dynamic>> selectedEvents,
  ) {
    final hintStyle = TextStyle(
      fontSize: 14,
      color: AppTheme.secondaryLabelColor(isDark),
    );
    if (_selectedDate == null) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Center(
            child: Text('Tap a date to view activities', style: hintStyle),
          ),
        ),
      ];
    }
    final count = selectedEvents.length;
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                DateFormat('MMM d, yyyy – EEEE').format(_selectedDate!),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.valueColor(isDark),
                ),
              ),
            ),
            const SizedBox(width: 8),
            StatusColors.buildStatusBadge(
              '$count ${count == 1 ? 'activity' : 'activities'}',
              StatusColors.statusBlue,
              isDark: isDark,
            ),
          ],
        ),
      ),
      if (selectedEvents.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Center(
            child: Text('No activities on this day', style: hintStyle),
          ),
        )
      else
        for (final event in selectedEvents) _dayTile(event, isDark),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final eventsByDay = _eventsByDay;
    final selectedEvents = _selectedDate != null
        ? eventsByDay[_selectedDate!] ?? <Map<dynamic, dynamic>>[]
        : <Map<dynamic, dynamic>>[];

    // The bottom clears the floating add button.
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, AppSpacing.fabClearance),
      children: [
        _calendarCard(isDark, eventsByDay),
        const SizedBox(height: 20),
        ..._dayList(isDark, selectedEvents),
      ],
    );
  }
}
