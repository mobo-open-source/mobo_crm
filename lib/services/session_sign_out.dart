import 'dart:async';
import 'dart:convert';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/company/session/company_session_manager.dart';
import '../core/security/secure_storage_service.dart';
import '../global_methods/services/isar_caching_service.dart';
import 'odoo_server_database.dart';
import 'storage_service.dart';

/// Signs the device out of the active Odoo account: the steps shared by the
/// Logout dialog and the sign-out that follows a session the server ended.
class SessionSignOut {
  SessionSignOut._();

  /// Clears what the device keeps for the active account and, unless told
  /// otherwise, ends its session on the server.
  ///
  /// By default every saved account is forgotten, and each of their sessions
  /// is ended on the server too: otherwise they stay live in Odoo's Devices
  /// list with nothing left on the device to use or end them. The active one
  /// is ended under the id Odoo last rotated it to. With [keepOtherAccounts]
  /// only the active account is forgotten; the others stay in the list.
  /// [endServerSession] is false when the server has already ended the
  /// active session.
  ///
  /// The server calls are fired and not awaited: a slow or unreachable server
  /// must not hold up the sign-out itself.
  static Future<void> signOut({
    bool keepOtherAccounts = false,
    bool endServerSession = true,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final url = prefs.getString('url') ?? '';
    final database = prefs.getString('database') ?? '';
    final selectedDatabase = prefs.getString('selectedDatabase') ?? '';
    final userLogin = prefs.getString('userLogin') ?? '';

    final ending = <Map<String, String>>[
      if (endServerSession)
        {
          'url': url,
          'database': database.isNotEmpty ? database : selectedDatabase,
          'sessionId': await CompanySessionManager.liveSessionId(),
        },
    ];
    final kept = <Map<String, dynamic>>[];
    for (final account in await StorageService().getAccounts()) {
      final isActive = account['url'] == url &&
          account['userLogin'] == userLogin &&
          (account['database'] == database ||
              account['database'] == selectedDatabase);
      if (isActive) continue;
      if (keepOtherAccounts) {
        kept.add(account);
      } else {
        ending.add({
          'url': (account['url'] ?? '').toString(),
          'database': (account['database'] ?? '').toString(),
          'sessionId': (account['sessionId'] ?? '').toString(),
        });
      }
    }

    final urlHistory = prefs.getStringList('urlHistory') ?? [];
    final hasSeenGetStarted = prefs.getBool('hasSeenGetStarted') ?? false;
    final biometricEnabled = prefs.getBool('biometricEnabled') ?? false;

    try {
      await IsarService.clearAllData();
    } catch (_) {}

    await StorageService().clearAllSessionData();
    if (keepOtherAccounts) {
      for (final db in {database, selectedDatabase}) {
        if (db.isEmpty) continue;
        await SecureStorageService().deletePassword(
          url: url,
          database: db,
          username: userLogin,
        );
      }
    } else {
      await SecureStorageService().deleteAllPasswords();
    }

    // Wipe any Odoo "trusted device" cookie left over from the TOTP
    // WebView, so a future login on this device isn't silently let
    // through without asking for the 2FA code again.
    try {
      await CookieManager.instance().deleteAllCookies();
    } catch (_) {}

    await OdooServerDatabase.clearPreferencesKeepingDatabases(prefs);

    await prefs.setStringList('urlHistory', urlHistory);
    await prefs.setBool('hasSeenGetStarted', hasSeenGetStarted);
    await prefs.setBool('biometricEnabled', biometricEnabled);
    if (kept.isNotEmpty) {
      await prefs.setString('loggedInAccounts', jsonEncode(kept));
    }

    await CompanySessionManager.clearSessionCache();

    for (final session in ending) {
      unawaited(
        CompanySessionManager.endServerSession(
          url: session['url']!,
          database: session['database']!,
          sessionId: session['sessionId']!,
        ),
      );
    }
  }
}
