import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/security/secure_storage_service.dart';
import '../../../../global_methods/services/isar_caching_service.dart';
import '../../../../initilisation.dart';
import '../../../../services/storage_service.dart';
import '../../../../utils/globals.dart';
import '../../../../utils/snackbar.dart';
import '../../../customers/provider/customer_data_provider.dart';
import '../../../discuss/providers/discuss_provider.dart';
import '../../../lead/providers/lead_data_provider.dart';
import '../../../login/server_setup_screen.dart';
import '../../../opportunity/providers/opportunity_data_provider.dart';
import '../../../quotation/provider/quotation_view_provider.dart';

/// A dialog widget that prompts the user to confirm logout.
///
/// Displays an AlertDialog with "Cancel" and "Log Out" buttons. If the user confirms,
/// the `_performLogout` method is called to clear app data, cached preferences,
/// and navigates the user to the `ServerSetupScreen`.
class LogoutDialog extends StatefulWidget {
  /// Constructor for [LogoutDialog].
  const LogoutDialog({super.key});

  @override
  State<LogoutDialog> createState() => _LogoutDialogState();
}

/// The state for [LogoutDialog] which manages loading state and logout process.
class _LogoutDialogState extends State<LogoutDialog> {
  /// Whether the logout is in progress; the confirm button shows a spinner while true.
  bool isLogoutLoading = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AlertDialog(
      backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      title: Text(
        "Confirm Logout",
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: isDark ? Colors.white : Colors.black,
          fontSize: 18,
        ),
      ),
      content: Text(
        'Are you sure you want to log out? Your session will be ended.',
        style: TextStyle(
          fontWeight: FontWeight.w400,
          color: isDark ? Colors.grey[400] : Colors.grey[700],
          fontSize: 15,
          height: 1.4,
        ),
      ),
      actions: [
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 48,
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    foregroundColor: AppStyle.primaryColor,
                    side: BorderSide(
                      color: AppStyle.primaryColor, width: 1.5
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    "Cancel",
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 16,
                      color: AppStyle.primaryColor,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: isLogoutLoading
                      ? null
                      : () async {
                          await _performLogout(context);
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppStyle.primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: isLogoutLoading
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          'Log Out',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Handles the full logout process:
  ///
  /// 1. Shows a loading dialog with animation.
  /// 2. Clears cached data using `IsarService`.
  /// 3. Saves necessary preferences like `urlHistory`, `hasSeenGetStarted`, and biometric settings.
  /// 4. Clears all providers for customers, leads, opportunities, and quotations.
  /// 5. Navigates the user to the `ServerSetupScreen`.
  ///
  /// [context] - BuildContext used for showing dialogs and navigation.
  Future<void> _performLogout(BuildContext context) async {
    setState(() => isLogoutLoading = true);

    final odooClient = Provider.of<OdooClientManager>(context, listen: false);
    final navigator = Navigator.of(context);
    // Looked up before the dialog is popped: once it is gone its context can
    // no longer be used. These providers live above the navigator, so they
    // outlive the logout and would hand the next account this one's filters,
    // group-by and lists unless they are reset below.
    final sessionResets = <void Function()>[
      Provider.of<OpportunityDataProvider>(context, listen: false).clearAll,
      Provider.of<LeadDataProvider>(context, listen: false).clearAll,
      Provider.of<CustomerDataProvider>(context, listen: false).clearAll,
      Provider.of<QuotationViewProvider>(context, listen: false).clearAllData,
      Provider.of<DiscussProvider>(context, listen: false).clearAll,
    ];

    // Read before the pop: this dialog's context is gone once it closes.
    final isDark = Theme.of(context).brightness == Brightness.dark;

    navigator.pop();

    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierLabel: '',
      barrierColor: Colors.black54,
      transitionDuration: Duration.zero,
      pageBuilder: (_, __, ___) {
        return Material(
          type: MaterialType.transparency,
          child: Center(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 40),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
              decoration: BoxDecoration(
                color: isDark ? Colors.grey[900] : Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppStyle.primaryColor.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: LoadingAnimationWidget.staggeredDotsWave(
                      color: AppStyle.primaryColor,
                      size: 50,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    "Logging out...",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Please wait while we process your request.",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: isDark ? Colors.grey[300] : Colors.grey[700],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    await Future.delayed(const Duration(seconds: 2));

    await IsarService.clearAllData();

    final prefs = await SharedPreferences.getInstance();
    List<String> urlHistory = prefs.getStringList('urlHistory') ?? [];
    bool isGetStarted = prefs.getBool('hasSeenGetStarted') ?? false;
    bool biometricEnabled = prefs.getBool('biometricEnabled') ?? false;
    await IsarService.clearAllData();

    await StorageService().clearAllSessionData();
    await SecureStorageService().deleteAllPasswords();
    odooClient.clearAll();
    await prefs.remove('loggedInAccounts');

    // Wipe any Odoo "trusted device" cookie left over from the TOTP
    // WebView, so a future login on this device isn't silently let
    // through without asking for the 2FA code again.
    try {
      await CookieManager.instance().deleteAllCookies();
    } catch (_) {}

    await prefs.clear();

    await prefs.setStringList('urlHistory', urlHistory);
    await prefs.setBool('hasSeenGetStarted', isGetStarted);
    await prefs.setBool('biometricEnabled', biometricEnabled);

    for (final reset in sessionResets) {
      try {
        reset();
      } catch (_) {}
    }

    if (navigator.mounted) {
      navigator.pop();
      navigator.pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (context) => ServerSetupScreen(),
        ),
        (route) => false,
      );
      if (context.mounted) {
        CustomSnackbar.showSuccess(context, "Logged out successfully");
      }
    }

    if (mounted) {
      setState(() => isLogoutLoading = false);
    }
  }
}
