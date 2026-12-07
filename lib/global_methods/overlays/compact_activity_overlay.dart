import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart';
import 'package:mobo_crm/global_methods/dialog%20boxes/activity_creation_dialog.dart';
import 'package:mobo_crm/utils/app_theme.dart';
import 'package:mobo_crm/global_methods/widgets/activity_icon.dart';
import 'package:mobo_crm/initilisation.dart';
import 'package:mobo_crm/models/activity_model/activity_model.dart';
import 'package:mobo_crm/providers/activity_provider.dart';
import 'package:mobo_crm/utils/globals.dart';
import 'package:mobo_crm/utils/snackbar.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/company/session/company_session_manager.dart';

/// A compact, dialog-style overlay that displays and manages activities
/// (`mail.activity`) for a specific Odoo record (lead, opportunity, partner, etc.).
///
/// Designed as a lighter, more focused alternative to the full bottom-sheet `ActivityOverlay`.
/// Features:
///   - Compact card-based list of activities
///   - Inline "Mark Done" and "Delete" buttons per activity
///   - Quick-create "+" button in header
///   - Loading / empty states with clean UI
///   - Small footprint (max ~70% screen height, constrained width)
///   - Closes on action success (mark done / delete)
class CompactActivityOverlay extends StatefulWidget {
  final int resId;
  final String resModel;
  final String recordName;
  final VoidCallback? onActivityChanged;

  const CompactActivityOverlay({
    super.key,
    required this.resId,
    required this.resModel,
    required this.recordName,
    this.onActivityChanged,
  });

  @override
  State<CompactActivityOverlay> createState() => _CompactActivityOverlayState();
}

/// State for [CompactActivityOverlay]: loads the record's `mail.activity` list through an
/// [ActivityProvider] and handles mark-done and delete actions inline.
class _CompactActivityOverlayState extends State<CompactActivityOverlay> {
  /// Provider that fetches and mutates the activities of the record in [CompactActivityOverlay.resId].
  late ActivityProvider _activityProvider;
  /// Whether the current user belongs to `base.group_system`, resolved by [canManageSkills].
  bool isAdmin = false;
  /// Ids of activities whose mark-done request is in flight, used to disable their button and show a spinner.
  final Set<int> _markingDoneIds = {};

  @override
  void initState() {
    super.initState();
    final client =
        Provider.of<OdooClientManager>(context, listen: false).client;
    if (client != null) {
      _activityProvider = ActivityProvider(client: client);
      _fetchActivities();
      canManageSkills();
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

  /// Checks whether the current user has admin permissions.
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
    if (!mounted) return;

    setState(() {
      isAdmin = admin;
    });
  }

  /// Loads the list of activities for the current record
  Future<void> _fetchActivities() async {
    await _activityProvider.fetchActivities(
      resId: widget.resId,
      resModel: widget.resModel,
    );
  }

  /// Marks the specified activity as completed
  Future<void> _markActivityDone(ActivityModel activity) async {
    if (_markingDoneIds.contains(activity.id)) return;
    setState(() => _markingDoneIds.add(activity.id));

    try {
      final success = await _activityProvider.markActivityDone(
        activityId: activity.id,
        resId: widget.resId,
        resModel: widget.resModel,
      );

      if (success) {
        widget.onActivityChanged?.call();
        if (mounted) {
          CustomSnackbar.showSuccess(context, 'Activity marked as done');
          Navigator.of(context).pop();
        }
      } else if (_activityProvider.error != null) {
        if (mounted) {
          CustomSnackbar.showError(context, _activityProvider.error!);
        }
      }
    } finally {
      if (mounted) setState(() => _markingDoneIds.remove(activity.id));
    }
  }

  /// Deletes the specified activity after confirmation
  Future<void> _deleteActivity(ActivityModel activity) async {
    final success = await _activityProvider.deleteActivity(
      activityId: activity.id,
      resId: widget.resId,
      resModel: widget.resModel,
    );

    if (success) {
      widget.onActivityChanged?.call();

      if (mounted) {
        CustomSnackbar.showSuccess(context, 'Activity deleted');

        Navigator.of(context).pop();
      }
    } else if (_activityProvider.error != null) {
      if (mounted) {
        CustomSnackbar.showError(context, _activityProvider.error!);
      }
    }
  }

  /// Opens the activity creation dialog
  void _showCreateActivityDialog() {
    showDialog(
      context: context,
      builder: (context) => AddActivityDialog(
        resId: widget.resId,
        model: widget.resModel,
        onSuccess: () {
          _fetchActivities();
          widget.onActivityChanged?.call();
        },
      ),
    );
  }

  /// Shows confirmation dialog before deleting an activity
  void _showDeleteConfirmation(ActivityModel activity) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Delete Activity',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: isDark ? Colors.white : Colors.black87,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'You\'re about to permanently delete this activity. Once deleted, it cannot be recovered.',
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: isDark ? Colors.grey[400] : Colors.black87,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.primaryColor,
                      side: const BorderSide(color: AppTheme.primaryColor, width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      Navigator.pop(context);
                      _deleteActivity(activity);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text(
                      'Delete',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// The empty state's action: the §5 primary button (48 tall, radius 12,
  /// 16 bold) sized to its label, with a plus in front.
  Widget _buildCreateButton(ActivityProvider provider) {
    return SizedBox(
      height: 48,
      child: ElevatedButton.icon(
        onPressed: provider.isCreating ? null : _showCreateActivityDialog,
        icon: const Icon(HugeIcons.strokeRoundedAdd01, size: 20),
        label: const Text('Create Activity'),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.primaryColor,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppTheme.primaryColor,
          disabledForegroundColor: Colors.white70,
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  /// What the dialog shows when the record has no activities: a Mobo
  /// calendar, the message, a line on what to do next and, for a user who may
  /// create activities, the [action] that does it.
  Widget _buildEmptyState(bool isDark, {Widget? action}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          HugeIcons.strokeRoundedCalendar03,
          size: 48,
          color: AppTheme.primaryColor,
        ),
        const SizedBox(height: 12),
        Text(
          'No Activities Found',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: isDark ? Colors.white : AppTheme.dark,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          action != null
              ? 'Schedule a call, meeting or to-do to plan your next step '
                  'and never miss a follow-up.'
              : 'No calls, meetings or to-dos are scheduled here yet.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            height: 1.4,
            color: AppTheme.secondaryLabelColor(isDark),
          ),
        ),
        if (action != null) ...[
          const SizedBox(height: 24),
          action,
        ],
      ],
    );
  }

  /// Shown instead of "No activities found" when the list could not be loaded,
  /// so a missing access right is not mistaken for an empty list.
  Widget _buildLoadError(String message, bool isDark) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 48,
            color: StatusColors.statusOrange,
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              height: 1.4,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.grey[300] : Colors.grey[700],
            ),
          ),
        ],
      ),
    );
  }

  /// Classifies activity based on deadline relative to current time
  ///
  /// Returns: 'overdue', 'today', 'tomorrow', or 'planned'
  String _getActivityState(ActivityModel activity) {
    final now = DateTime.now();
    final deadline = DateTime.parse(activity.dateDeadline);

    if (deadline.isBefore(now)) {
      return 'overdue';
    } else if (deadline.day == now.day &&
        deadline.month == now.month &&
        deadline.year == now.year) {
      return 'today';
    } else if (deadline.difference(now).inDays == 1) {
      return 'tomorrow';
    } else {
      return 'planned';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ChangeNotifierProvider<ActivityProvider>.value(
      value: _activityProvider,
      child: Consumer<ActivityProvider>(
        builder: (context, provider, child) {
          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.all(16),
            child: Container(
              width: MediaQuery.of(context).size.width * 0.9,
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.7,
                maxWidth: 400,
              ),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Activities',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? Colors.white : AppTheme.dark,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                widget.recordName,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.secondaryLabelColor(isDark),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(
                            HugeIcons.strokeRoundedCancel01,
                            size: 18,
                          ),
                          style: IconButton.styleFrom(
                            foregroundColor: isDark ? Colors.grey[400] : Colors.black54,
                            padding: const EdgeInsets.all(6),
                            minimumSize: const Size(32, 32),
                          ),
                        ),
                      ],
                    ),
                  ),

                  Flexible(
                    child: provider.isLoading
                        ? Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const CircularProgressIndicator(),
                                const SizedBox(height: 16),
                                Text(
                                  'Loading activities...',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: isDark ? Colors.grey[400] : Colors.grey[600],
                                  ),
                                ),
                              ],
                            ),
                          )
                        : provider.activities.isEmpty && provider.error != null
                        ? _buildLoadError(provider.error!, isDark)
                        : provider.activities.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.all(24),
                                child: _buildEmptyState(
                                  isDark,
                                  action: isAdmin
                                      ? _buildCreateButton(provider)
                                      : null,
                                ),
                              )
                            : ListView.builder(
                                shrinkWrap: true,
                                padding: const EdgeInsets.all(12),
                                itemCount: provider.activities.length,
                                itemBuilder: (context, index) {
                                  final activity = provider.activities[index];
                                  final activityState =
                                      _getActivityState(activity);
                                  final activityTypeName =
                                      activity.activityTypeId.isNotEmpty
                                          ? (activity.activityTypeId[1]
                                                  ?.toString() ??
                                              'Activity')
                                          : 'Activity';
                                  final assigneeName =
                                      activity.userId.isNotEmpty
                                          ? (activity.userId[1]?.toString() ??
                                              'Unassigned')
                                          : 'Unassigned';

                                  final hasValidSummary =
                                      activity.summary.isNotEmpty &&
                                          activity.summary != 'false' &&
                                          activity.summary != 'null';
                                  final displaySummary = hasValidSummary
                                      ? activity.summary
                                      : activityTypeName;

                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    decoration: BoxDecoration(
                                      color: isDark ? Colors.grey[850] : Colors.grey[50],
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: isDark ? Colors.grey[700]! : Colors.grey[200]!,
                                        width: 1,
                                      ),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Row(
                                                      children: [
                                                        Expanded(
                                                          child: Text(
                                                            displaySummary,
                                                            style:
                                                                const TextStyle(
                                                              fontSize: 13,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                            ),
                                                            maxLines: 4,
                                                            overflow:
                                                                TextOverflow
                                                                    .visible,
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                            width: 8),
                                                        ActivityIcon(
                                                          activityType:
                                                              activityTypeName,
                                                          activityState:
                                                              activityState,
                                                          isLabel: true,
                                                          size: 13,
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 4),
                                                    Text(
                                                      assigneeName,
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: isDark ? Colors.grey[400] : Colors.black54,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (activity.note.isNotEmpty) ...[
                                            const SizedBox(height: 8),
                                            Text(
                                              "Note: ${activity.note.replaceAll(RegExp(r'<[^>]*>'), '')}",
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: isDark ? Colors.grey[400] : Colors.grey[700],
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                          const SizedBox(height: 8),
                                          Row(
                                            children: [
                                              Icon(
                                                HugeIcons
                                                    .strokeRoundedCalendar03,
                                                size: 13,
                                                color: Colors.grey[500],
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                DateFormat('MMM dd, yyyy')
                                                    .format(
                                                  DateTime.parse(
                                                      activity.dateDeadline),
                                                ),
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                                                ),
                                              ),
                                            ],
                                          ),
                                          SizedBox(height: 10),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: SizedBox(
                                                  height: 45,
                                                  child: OutlinedButton(
                                                    onPressed: () =>
                                                        _showDeleteConfirmation(
                                                            activity),
                                                    style: OutlinedButton
                                                        .styleFrom(
                                                      foregroundColor:AppStyle.primaryColor,
                                                      side: BorderSide(
                                                        color:AppStyle.primaryColor,
                                                      ),
                                                      shape:
                                                          RoundedRectangleBorder(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(8),
                                                      ),
                                                    ),
                                                    child: Text(
                                                      "Delete",
                                                      style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        fontSize: 14,
                                                        color: AppStyle.primaryColor,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: SizedBox(
                                                  height: 45,
                                                  child: ElevatedButton(
                                                    onPressed: _markingDoneIds.contains(activity.id)
                                                        ? null
                                                        : () => _markActivityDone(activity),
                                                    style: ElevatedButton.styleFrom(
                                                      backgroundColor: AppStyle.primaryColor,
                                                      disabledBackgroundColor: AppStyle.primaryColor.withValues(alpha: 0.6),
                                                      foregroundColor: Colors.white,
                                                      disabledForegroundColor: Colors.white,
                                                      padding: const EdgeInsets.symmetric(horizontal: 6),
                                                      shape: RoundedRectangleBorder(
                                                        borderRadius: BorderRadius.circular(8),
                                                      ),
                                                      elevation: 0,
                                                      shadowColor: Colors.transparent,
                                                    ),
                                                    child: _markingDoneIds.contains(activity.id)
                                                        ? const SizedBox(
                                                            width: 18,
                                                            height: 18,
                                                            child: CircularProgressIndicator(
                                                              strokeWidth: 2,
                                                              color: Colors.white,
                                                            ),
                                                          )
                                                        : const Text(
                                                            'Mark as Done',
                                                            maxLines: 1,
                                                            overflow: TextOverflow.ellipsis,
                                                            style: TextStyle(
                                                              fontWeight: FontWeight.bold,
                                                              fontSize: 14,
                                                            ),
                                                          ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Helper class with static method to show `CompactActivityOverlay` as a dialog
class CompactActivityOverlayHelper {
  /// Opens the compact activity overlay dialog for the specified record
  ///
  /// Parameters:
  ///   - [context]             BuildContext
  ///   - [resId]               Record ID
  ///   - [resModel]            Odoo model name
  ///   - [recordName]          Display name of the record
  ///   - [onActivityChanged]   Optional callback after activity changes
  static void showActivityOverlay({
    required BuildContext context,
    required int resId,
    required String resModel,
    required String recordName,
    VoidCallback? onActivityChanged,
  }) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => CompactActivityOverlay(
        resId: resId,
        resModel: resModel,
        recordName: recordName,
        onActivityChanged: onActivityChanged,
      ),
    );
  }
}
