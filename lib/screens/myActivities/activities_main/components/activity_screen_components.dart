import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:mobo_crm/global_methods/widgets/activity_icon.dart';
import 'package:mobo_crm/global_methods/widgets/no_results_empty_state.dart';
import 'package:mobo_crm/global_methods/widgets/shimmer/custom_shimmer.dart';
import 'package:mobo_crm/initilisation.dart';
import 'package:mobo_crm/screens/myActivities/activities_main/activity_main_provider.dart';
import 'package:provider/provider.dart';

import 'package:url_launcher/url_launcher.dart';

import 'package:url_launcher/url_launcher_string.dart';

import '../../../../utils/app_theme.dart';
import '../../../../utils/globals.dart';
import '../../../../utils/snackbar.dart';

/// A card widget that displays a single activity with its details.
///
/// Features:
/// - Shows activity summary or type if summary is 'N/A'.
/// - Displays related record name if available.
/// - Shows deadline, assigned user, and activity type.
/// - Indicates activity state (overdue, today, planned) with a badge.
/// - Provides quick action buttons for Call, SMS, WhatsApp, and Email.
/// - Supports popup menu for marking activity as done or cancelling.
/// - Adapts UI for dark and light themes.
///
/// Parameters:
/// - [activity]: A map containing activity details such as:
///   - 'summary', 'activity_type_id', 'date_deadline', 'res_name',
///     'user_id', 'contact_name', 'contact_phone', 'contact_mobile',
///     'contact_email'
class ActivityMainCard extends StatelessWidget {
  final Map<String, dynamic> activity;

  const ActivityMainCard({super.key, required this.activity});

  /// Returns a color representing the state of the activity.
  /// - 'overdue' → red
  /// - 'today' → orange
  /// - 'planned' → green
  /// - default → grey
  Color getActivityStateColor(String activityState) {
    switch (activityState) {
      case 'overdue':
        return StatusColors.statusRed;
      case 'today':
        return StatusColors.statusOrange;
      case 'planned':
        return StatusColors.statusGreen;
      default:
        return StatusColors.statusGrey;
    }
  }

  /// Returns a string label representing the state of the activity.
  /// - 'overdue' → "Overdue"
  /// - 'today' → "Today"
  /// - 'planned' → "Planned"
  /// - default → "Unknown"
  String getActivityStateValue(String activityState) {
    switch (activityState) {
      case 'overdue':
        return "Overdue";
      case 'today':
        return "Today";
      case 'planned':
        return "Planned";
      default:
        return "Unknown";
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activityTypeRaw = activity['activity_type_id'] ?? [0, 'Unknown'];
    final activityType = activityTypeRaw[1] ?? 'Unknown';
    final deadline =
        DateTime.tryParse(activity['date_deadline'] ?? '')?.toLocal();

    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);

    String activityState = 'planned';
    if (deadline != null) {
      final deadlineDate =
          DateTime(deadline.year, deadline.month, deadline.day);
      if (deadlineDate.isBefore(todayDate)) {
        activityState = 'overdue';
      } else if (deadlineDate.isAtSameMomentAs(todayDate)) {
        activityState = 'today';
      }
    }

    return Consumer2<OdooClientManager, ActivitiesMainProvider>(
        builder: (context, odooProvider, activitiesProvider, child) {
      return Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.cardGap),
        decoration: AppTheme.flatCardDecoration(isDark),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              activitiesProvider.showActivityDetailsDialog(context, activity, activityType);
            },
            borderRadius: BorderRadius.circular(AppRadius.md),
            splashColor: AppStyle.primaryColor.withValues(alpha: 0.08),
            highlightColor: AppStyle.primaryColor.withValues(alpha: 0.04),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  // No right inset: the ⋮'s 32px tap box then puts its dots
                  // on the right edge of the values below.
                  padding: const EdgeInsets.only(left: 14, top: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      ActivityIcon(
                        activityType: activityType,
                        activityState: activityState,
                        filled: false,
                        radius: 16,
                        size: 15,
                        // Neutral, like the secondary labels: the badge
                        // beside it already carries the state colour.
                        overrideColor:
                            isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          activity['summary'] == 'N/A'
                              ? activityType
                              : activity['summary'] ?? 'No Summary',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            color: AppTheme.primaryColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusColors.buildStatusBadge(
                        getActivityStateValue(activityState),
                        getActivityStateColor(activityState),
                        isDark: isDark,
                      ),
                      const SizedBox(width: 8),
                      PopupMenuButton<String>(
                        position: PopupMenuPosition.under,
                        padding: EdgeInsets.zero,
                        splashRadius: 16,
                        child: SizedBox(
                          width: 32,
                          height: 32,
                          child: Center(
                            child: Icon(
                              Icons.more_vert,
                              color: isDark ? Colors.grey[400] : Colors.grey[600],
                              size: 20,
                            ),
                          ),
                        ),
                        itemBuilder: (context) {
                          final itemTextColor =
                              isDark ? Colors.white : Colors.black87;
                          return [
                            PopupMenuItem<String>(
                              value: 'edit',
                              child: Text(
                                'Edit',
                                style: TextStyle(color: itemTextColor),
                              ),
                            ),
                            PopupMenuItem<String>(
                              value: 'mark_done',
                              child: Text(
                                'Mark as Done',
                                style: TextStyle(color: itemTextColor),
                              ),
                            ),
                            const PopupMenuItem<String>(
                              value: 'Cancel',
                              child: Text(
                                'Cancel',
                                style:
                                    TextStyle(color: StatusColors.statusRed),
                              ),
                            ),
                          ];
                        },
                        onSelected: (value) =>
                            activitiesProvider.handleActivityAction(
                                activity, value, odooProvider.client!, context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(left: 14, right: 14, bottom: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (activity['res_name'] != null)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Related to',
                              style: TextStyle(
                                color: isDark ? Colors.grey[400] : Colors.grey[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Flexible(
                              child: Text(
                                activity['res_name'],
                                style: TextStyle(
                                  color: isDark ? Colors.white : Colors.black,
                                  fontWeight: FontWeight.normal,
                                  fontSize: 14,
                                ),
                                textAlign: TextAlign.end,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      const SizedBox(height: 8),
                      if (activity['date_deadline'] != null)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Deadline',
                              style: TextStyle(
                                color: isDark ? Colors.grey[400] : Colors.grey[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Flexible(
                              child: Text(
                                activity['date_deadline'] ?? '--/--/--',
                                style: TextStyle(
                                  color: isDark ? Colors.white : Colors.black,
                                  fontWeight: FontWeight.normal,
                                  fontSize: 14,
                                ),
                                textAlign: TextAlign.end,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      const SizedBox(height: 8),
                      if (activity['user_id'] != null)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Assigned to',
                              style: TextStyle(
                                color: isDark ? Colors.grey[400] : Colors.grey[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Flexible(
                              child: Text(
                                activity['user_id'][1],
                                style: TextStyle(
                                  color: isDark ? Colors.white : Colors.black,
                                  fontWeight: FontWeight.normal,
                                  fontSize: 14,
                                ),
                                textAlign: TextAlign.end,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Activity Type',
                            style: TextStyle(
                              color: isDark ? Colors.grey[400] : Colors.grey[600],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Text(
                              activityType,
                              style: TextStyle(
                                color: isDark ? Colors.white : Colors.black,
                                fontWeight: FontWeight.normal,
                                fontSize: 14,
                              ),
                              textAlign: TextAlign.end,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      _buildActionButtons(context, activity, activityType),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  /// Builds the row of action buttons (Call, SMS, WhatsApp, Email).
  Widget _buildActionButtons(BuildContext context,
      Map<String, dynamic> activity, String activityType) {
    final contactName = activity['contact_name'] ?? "Mr [name]";
    final contactPhone = activity['contact_phone'];
    final contactMobile = activity['contact_mobile'];
    final contactEmail = activity['contact_email'];

    String? phoneNumber;
    if (contactMobile != null && contactMobile.toString().trim().isNotEmpty) {
      phoneNumber = contactMobile.toString();
    } else if (contactPhone != null &&
        contactPhone.toString().trim().isNotEmpty) {
      phoneNumber = contactPhone.toString();
    }
    final message =
        "Hello $contactName , this is ${activity['user_id'][1]}  I’m following up on your interest in our services. Let me know a convenient time to discuss your requirements further. Looking forward to assisting you!";
    List<Widget> buttons = [];
    final subject =
        "Regarding your recent inquiry about ${activity['res_name']}";

    final body =
        "Hello,\n\nI hope this message finds you well. I am reaching out to follow up on your recent inquiry. Please let me know how we can assist you further.\n\nBest regards,\n${activity["user_id"][1]}";

    buttons.add(
      _buildActionButton(
        icon: HugeIcons.strokeRoundedCall,
        label: 'Call',
        color: StatusColors.statusBlue,
        onTap: () => _makePhoneCall(context, phoneNumber),
      ),
    );

    buttons.add(
      _buildActionButton(
        icon: HugeIcons.strokeRoundedMessage01,
        label: 'SMS',
        color: StatusColors.statusOrange,
        onTap: () => _sendSMS(context, phoneNumber!, message),
      ),
    );

    buttons.add(
      _buildActionButton(
        icon: HugeIcons.strokeRoundedWhatsapp,
        label: 'WhatsApp',
        color: StatusColors.statusGreen,
        onTap: () => _openWhatsAppChat(context, phoneNumber!, message),
      ),
    );

    if (contactEmail != null &&
        contactEmail != false &&
        contactEmail.toString().isNotEmpty) {
      buttons.add(
        _buildActionButton(
          icon: HugeIcons.strokeRoundedMail02,
          label: 'Email',
          color: StatusColors.statusRed,
          onTap: () => _sendEmail(
            body: body,
            subject: subject,
            context,
            contactEmail.toString(),
          ),
        ),
      );
    }

    if (buttons.isEmpty) {
      return const SizedBox.shrink();
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: buttons,
    );
  }

  /// Builds an individual action button with an icon, label, and color.
  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: label,
      child: Material(
        color: color.withValues(alpha: 0.1),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashColor: color.withValues(alpha: 0.2),
          highlightColor: color.withValues(alpha: 0.1),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Icon(
              icon,
              color: color,
              size: 20,
            ),
          ),
        ),
      ),
    );
  }

  /// Shows a snackbar message.
  void _showSnackbar(BuildContext context, String message) {
    CustomSnackbar.showWarning(context, message);
  }

  /// Initiates a phone call using the device dialer.
  Future<void> _makePhoneCall(BuildContext context, String? phoneNumber) async {
    if (phoneNumber == null || phoneNumber.trim().isEmpty) {
      _showSnackbar(context, 'No phone number found');
      return;
    }

    final phoneUrl = 'tel:$phoneNumber';

    await launchUrlString(phoneUrl);
  }

  /// Sends an SMS message to the provided phone number.
  Future<void> _sendSMS(
      BuildContext context, String? phoneNumber, String message) async {
    if (phoneNumber == null || phoneNumber.trim().isEmpty) {
      _showSnackbar(context, 'No phone number found');
      return;
    }

    final smsUrl = Uri.encodeFull('sms:$phoneNumber?body=$message');
    await launchUrlString(smsUrl);
  }

  /// Opens a WhatsApp chat with the provided number and message.
  Future<void> _openWhatsAppChat(
      BuildContext context, String? phoneNumber, String message) async {
    if (phoneNumber == null || phoneNumber.trim().isEmpty) {
      _showSnackbar(context, 'No WhatsApp number found');
      return;
    }

    final whatsappUri = Uri.parse(
        'https://wa.me/$phoneNumber?text=${Uri.encodeComponent(message)}');
    if (await canLaunchUrl(whatsappUri)) {
      await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
    } else if (context.mounted) {
      _showSnackbar(context, 'Could not open WhatsApp');
    }
  }

  /// Sends an email using the device email client.
  Future<void> _sendEmail(
    BuildContext context,
    String? email, {
    String subject = "Regarding your recent inquiry",
    String body =
        "Hello,\n\nI hope this message finds you well. I am reaching out to follow up on your recent inquiry. Please let me know how we can assist you further.\n\nBest regards,\n[Your Name]",
  }) async {
    if (email == null || email.trim().isEmpty) {
      _showSnackbar(context, 'No email found');
      return;
    }

    final String encodedSubject = Uri.encodeComponent(subject);
    final String encodedBody = Uri.encodeComponent(body);

    final Uri emailUri =
        Uri.parse("mailto:$email?subject=$encodedSubject&body=$encodedBody");

    if (await canLaunchUrl(emailUri)) {
      await launchUrl(emailUri);
    } else if (context.mounted) {
      _showSnackbar(context, 'Could not launch Email');
    }
  }
}

/// A list view widget that displays multiple activities using [ActivityMainCard].
///
/// If the activities list is empty, shows a friendly empty state with an icon
/// and message encouraging the user to create a new activity.
///
/// Parameters:
/// - [activities]: A list of activity maps to display.
class ActivityListView extends StatefulWidget {
  final List<dynamic> activities;

  const ActivityListView({super.key, required this.activities});

  @override
  State<ActivityListView> createState() => _ActivityListViewState();
}

/// State for [ActivityListView]; remembers whether the "Planned Activities" group is expanded.
class _ActivityListViewState extends State<ActivityListView> {
  /// Whether the activity cards under the group header are shown.
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    if (widget.activities.isEmpty) {
      return _buildEmptyState(context);
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, AppSpacing.fabClearance),
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Expanded(child: Divider(color: isDark ? Colors.grey[700] : Colors.grey[300])),
                Icon(
                  _expanded ? Icons.expand_more : Icons.expand_less_sharp,
                  color: isDark ? Colors.grey[400] : Colors.black54,
                ),
                const SizedBox(width: 8),
                Container(
                  width: 26,
                  height: 26,
                  decoration: const BoxDecoration(
                    color: Colors.black,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${widget.activities.length > 99 ? '99+' : widget.activities.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Planned Activities',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                ),
                const SizedBox(width: 8),
                Expanded(child: Divider(color: isDark ? Colors.grey[700] : Colors.grey[300])),
              ],
            ),
          ),
        ),

        const SizedBox(height: 8),
        if (_expanded)
          ...widget.activities
              .map((activity) => ActivityMainCard(activity: activity)),
      ],
    );
  }

  /// Builds the "No Activities Found" state, centred in the tab's full height.
  ///
  /// It stays scrollable so pull-to-refresh works on an empty tab.
  Widget _buildEmptyState(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: const Center(
            child: NoResultsEmptyState(
              emptyTitle: 'No Activities Found',
              centered: true,
            ),
          ),
        ),
      ),
    );
  }
}

/// A shimmer loading placeholder for the activity list.
///
/// Used while fetching activities from the server to indicate
/// that data is loading.
class ShimmerActivityList extends StatelessWidget {
  const ShimmerActivityList({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 6,
      itemBuilder: (context, index) => const ShimmerActivityCard(),
    );
  }
}
