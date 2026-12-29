import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:odoo_rpc/odoo_rpc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../models/LoginPage/session_model.dart';
import '../../../services/auth_service.dart';
import '../../../services/odoo_server_database.dart';
import '../../../services/storage_service.dart';
import '../../security/secure_storage_service.dart';
import '../../security/self_signed.dart';
import '../services/connectivity_service.dart';
import 'odoo_compat.dart';

/// The server no longer accepts the active session: it was logged out in
/// Odoo (Preferences → Security → Devices), the password changed, or
/// `db_name` moved the server to another database. A
/// [OdooSessionExpiredException], so every screen that already handles an
/// expired session handles this one too.
class SessionEndedException extends OdooSessionExpiredException {
  SessionEndedException() : super(userMessage);

  /// What the user is told.
  static const String userMessage =
      'Your session has expired. Please sign in again.';

  @override
  String toString() => userMessage;
}

/// Central manager for Odoo session lifecycle, authentication,
/// company context handling, and RPC calls with automatic session refresh.
///
/// This is a **static-only** utility class that:
/// - Manages cached session & OdooClient
/// - Persists/restores session via SharedPreferences + secure storage
/// - Handles company switching
/// - Wraps RPC calls so that a session the server ended signs the user out
class CompanySessionManager {
  /// The current RPC client, or null until a session has been established; recreated by [getClientEnsured] when needed.
  static OdooClient? _client;

  /// In-memory copy of the stored session, so most calls avoid reading SharedPreferences.
  static SessionModel? _cachedSession;

  /// The re-login currently running, shared so concurrent auth failures wait for one [refreshSession]; null when idle.
  static Future<bool>? _refreshInFlight;

  /// When [_client] was last created or validated, used with [_sessionCacheValidDuration].
  static DateTime? _lastAuthTime;

  /// How long a client created by [getClientEnsured] is reused without re-checking connectivity and the stored session.
  static const Duration _sessionCacheValidDuration = Duration(minutes: 5);

  /// Callback registered with [registerSessionListener], invoked whenever the active session changes.
  static Function(SessionModel)? _onSessionUpdated;

  /// Add to every request that sends the session cookie outside the RPC
  /// client (image loads, raw HTTP). Those responses are never read for a
  /// rotated cookie, so they must not be the request that triggers Odoo 19's
  /// periodic session rotation — or the new id is lost and the old one dies.
  static const Map<String, String> skipSessionRotationHeader = {
    'X-Odoo-Skip-Session-Rotation-Interval': '1',
  };

  /// Register a callback that is called whenever the active session changes
  static void registerSessionListener(Function(SessionModel) callback) {
    _onSessionUpdated = callback;
  }

  /// Odoo 19+ rotates the session id every few hours and deletes the old one
  /// two minutes later; the new id only arrives as a Set-Cookie on an
  /// ordinary response. odoo_rpc adopts it in memory, but anything built
  /// from the stored id afterwards — the next client, cookie headers — kept
  /// sending the dead one, and Odoo answers that with an HTML page
  /// ("FormatException: <!DOCTYPE html>") instead of JSON.
  static OdooClient _trackSessionRotation(OdooClient client) {
    client.sessionStream.listen((session) {
      // A dead session's answer carries a new, anonymous cookie, which
      // odoo_rpc drops again as it reports the session expired: by now the
      // client no longer holds it, and it must not be stored.
      if (client.sessionId?.id != session.id) return;
      _persistRotatedSessionId(session.id);
    });
    return client;
  }

  /// Stores a session id rotated by the server in the cached session and in SharedPreferences (`sessionId`).
  ///
  /// Ignores an empty id and notifies the session listener when the cached id changes.
  static Future<void> _persistRotatedSessionId(String newSessionId) async {
    // Empty means the server ended the session; callWithSession() handles it.
    if (newSessionId.isEmpty) return;
    // In memory first, so a client lookup racing the write below already
    // sees the new id.
    final current = _cachedSession;
    if (current != null && current.sessionId != newSessionId) {
      _cachedSession = current.withSessionId(newSessionId);
      _onSessionUpdated?.call(_cachedSession!);
    }
    final prefs = await SharedPreferences.getInstance();
    final storedId = prefs.getString('sessionId');
    if (storedId != newSessionId) {
      await prefs.setString('sessionId', newSessionId);
      // The saved account row too, so switching back to this account later
      // uses the live id rather than the one Odoo deletes after rotating.
      if (storedId != null && storedId.isNotEmpty) {
        await StorageService().updateAccountSessionId(
          url: prefs.getString('url') ?? '',
          oldSessionId: storedId,
          newSessionId: newSessionId,
        );
      }
    }
  }

  /// Whether [e] looks like an authentication failure (HTTP 401/403, expired session or an HTML login page) that a re-login may fix.
  static bool _isAuthError(Object e) {
    final errorStr = e.toString().toLowerCase();
    return errorStr.contains('401') ||
        errorStr.contains('unauthorized') ||
        errorStr.contains('access denied') ||
        errorStr.contains('invalid session') ||
        errorStr.contains('session expired') ||
        errorStr.contains('authentication') ||
        errorStr.contains('forbidden') ||
        errorStr.contains('403') ||
        // Once the session is gone Odoo can answer a JSON-RPC call with its
        // HTML login/db-selector page, which surfaces as a FormatException.
        errorStr.contains('<!doctype html') ||
        errorStr.contains('<html');
  }

  /// Force reload session data from SharedPreferences
  static Future<void> forceRefreshFromPrefs() async {
    _cachedSession = null;
    await getCurrentSession();
  }

  /// Returns currently active session (from cache or preferences)
  static Future<SessionModel?> getCurrentSession() async {
    if (_cachedSession != null) return _cachedSession;

    final prefs = await SharedPreferences.getInstance();
    final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
    if (!isLoggedIn) return null;

    final String? sessionId = prefs.getString('sessionId');
    final int? userId = prefs.getInt('userId');
    final String? url = prefs.getString('url');

    if (sessionId == null ||
        sessionId.isEmpty ||
        userId == null ||
        url == null ||
        url.isEmpty) {
      return null;
    }

    final List<String> allowedRaw =
        prefs.getStringList('allowed_company_ids') ?? [];
    final List<int> allowedCompanyIds = allowedRaw
        .map((e) => int.tryParse(e) ?? 0)
        .where((e) => e > 0)
        .toList();

    final session = SessionModel(
      sessionId: sessionId,
      userName: prefs.getString('userName'),
      userLogin: prefs.getString('userLogin'),
      userId: userId,
      serverVersion: prefs.getString('serverVersion'),
      userLang: prefs.getString('userLang'),
      partnerId: prefs.getInt('partnerId'),
      userTimezone: prefs.getString('userTimezone'),
      companyId: prefs.getInt('companyId'),
      companyName: prefs.getString('company_name'),
      isSystem: prefs.getBool('isSystem') ?? false,
      version: prefs.getInt('version'),
      allowedCompanyIds: allowedCompanyIds,
    );

    _cachedSession = session;
    ConnectivityService.instance.setCurrentServerUrl(url);
    return session;
  }

  /// Quick check if any login state is stored
  static Future<bool> isSessionValid() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('isLoggedIn') ?? false;
  }

  /// Reloads the session from SharedPreferences after a login elsewhere and notifies the session listener.
  ///
  /// The listener is not called when no valid session is stored.
  static Future<void> notifySessionCreated() async {
    await forceRefreshFromPrefs();
    final session = await getCurrentSession();
    if (session != null) {
      _onSessionUpdated?.call(session);
    }
  }

  /// Initialize session from browser/cookie-based login (webview / SSO case)
  static Future<void> loginFromBrowserSession({
    required String sessionId,
    required String url,
    required String database,
    required Map<String, dynamic> sessionInfo,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setBool('isLoggedIn', true);
    await prefs.setString('url', url);
    await prefs.setString('database', database);
    await prefs.setString('sessionId', sessionId);

    await prefs.setInt('userId', sessionInfo['uid']);
    await prefs.setString('userName', sessionInfo['name']);
    await prefs.setString('userLogin', sessionInfo['login']);
    await prefs.setString(
      'serverVersion',
      sessionInfo['server_version'].toString(),
    );
    await prefs.setString(
      'userLang',
      sessionInfo['user_context']['lang'] ?? 'en_US',
    );
    await prefs.setString(
      'userTimezone',
      sessionInfo['user_context']['tz'] ?? 'UTC',
    );
    await prefs.setInt('partnerId', sessionInfo['partner_id']);
    await prefs.setInt('companyId', sessionInfo['company_id']);
    await prefs.setString('company_name', sessionInfo['company_name']);
    await prefs.setBool('isSystem', sessionInfo['is_system'] ?? false);

    final odooSession = OdooSession(
      id: sessionId,
      dbName: database,
      userId: sessionInfo['uid'],
      partnerId: sessionInfo['partner_id'],
      userLogin: sessionInfo['login'],
      userName: sessionInfo['name'],
      userLang: sessionInfo['user_context']['lang'] ?? 'en_US',
      userTz: sessionInfo['user_context']['tz'] ?? 'UTC',
      isSystem: sessionInfo['is_system'] ?? false,
      serverVersion: sessionInfo['server_version'].toString(),
      companyId: sessionInfo['company_id'],
      allowedCompanies: [],
    );

    // Not closing `_client` here: see clearSessionCache() for why closing an
    // OdooClient that wraps the shared `ioClient` is unsafe.
    _client = _trackSessionRotation(
        OdooClient(url, sessionId: odooSession, httpClient: ioClient));

    _cachedSession = SessionModel(
      sessionId: sessionId,
      userId: sessionInfo['uid'],
      userName: sessionInfo['name'],
      userLogin: sessionInfo['login'],
      serverVersion: odooSession.serverVersion,
      userLang: odooSession.userLang,
      partnerId: odooSession.partnerId,
      userTimezone: odooSession.userTz,
      companyId: odooSession.companyId,
      companyName: sessionInfo['company_name'],
      isSystem: odooSession.isSystem,
    );

    _lastAuthTime = DateTime.now();
    _onSessionUpdated?.call(_cachedSession!);
  }

  /// Standard login flow: authenticate → save session → create OdooClient
  static Future<bool> loginAndSaveSession({
    required String serverUrl,
    required String database,
    required String userLogin,
    required String password,
    dynamic existingSessionId,
    bool autoLoadCompanies = true,
  }) async {
    String normalizedUrl = serverUrl.trim();
    if (!normalizedUrl.startsWith('http://') &&
        !normalizedUrl.startsWith('https://')) {
      normalizedUrl = 'https://$normalizedUrl';
    }

    try {
      await ConnectivityService.instance.ensureInternetOrThrow();
      await ConnectivityService.instance.ensureServerReachable(normalizedUrl);
    } catch (e) {
      rethrow;
    }

    final authService = AuthService();
    final SessionModel? sessionModel = await authService.authenticateOdoo(
      url: normalizedUrl,
      database: database,
      username: userLogin,
      password: password,
      sessionId: existingSessionId,
    );

    if (sessionModel == null) return false;

    // Before anything is saved, and in the one routine every sign-in goes
    // through (password, two-factor, switching account, and the automatic
    // re-login), so an expired database is refused whichever way it is
    // reached. Throws DatabaseExpiredException.
    await authService.ensureDatabaseNotExpired(
        normalizedUrl, sessionModel.sessionId);

    final storage = StorageService();
    await storage.saveSession(sessionModel);
    await storage.saveLoginState(
      isLoggedIn: true,
      database: database,
      url: normalizedUrl,
    );

    final prefs = await SharedPreferences.getInstance();
    final db = prefs.getString('database') ?? '';
    final sessionId = prefs.getString('sessionId') ?? '';
    final serverVersion = prefs.getString('serverVersion') ?? '';
    final userLang = prefs.getString('userLang') ?? '';
    final allowedIdStrings = prefs.getStringList('allowed_company_ids') ?? [];
    final allowedCompanies = allowedIdStrings
        .map((idStr) {
          final id = int.tryParse(idStr);
          return id != null && id > 0 ? Company(id: id, name: '') : null;
        })
        .whereType<Company>()
        .toList();
    final session = OdooSession(
      id: sessionId,
      userId: prefs.getInt('userId') ?? 0,
      partnerId: prefs.getInt('partnerId') ?? 0,
      userLogin: prefs.getString('userLogin') ?? '',
      userName: prefs.getString('userName') ?? '',
      userLang: userLang,
      userTz: '',
      isSystem: prefs.getBool('isSystem') ?? false,
      dbName: db,
      serverVersion: serverVersion,
      companyId: prefs.getInt('companyId') ?? 1,
      allowedCompanies: allowedCompanies,
    );
    // Not closing `_client` here: see clearSessionCache().
    _client = null;

    _client = _trackSessionRotation(
        OdooClient(normalizedUrl, sessionId: session, httpClient: ioClient));
    _cachedSession = sessionModel;
    _lastAuthTime = DateTime.now();

    ConnectivityService.instance.setCurrentServerUrl(normalizedUrl);
    _onSessionUpdated?.call(sessionModel);
    await OdooServerDatabase.rememberDatabase(normalizedUrl, database);

    return true;
  }

  /// Clear in-memory session & client (does **not** clear persistent storage)
  static Future<void> clearSessionCache() async {
    _cachedSession = null;
    // Do NOT call `_client?.close()` here: every OdooClient in this app
    // shares the single app-wide `ioClient` (see self_signed.dart). Closing
    // one instance closes that shared HttpClient for good: every
    // subsequent request anywhere in the app then fails with
    // "Client is already closed" until the app is restarted. Just drop
    // the reference; a fresh OdooClient below reuses the still-open client.
    _client = null;
    _lastAuthTime = null;
    _refreshInFlight = null;
  }

  /// Change active company and update stored session
  static Future<bool> restoreSession({required int companyId}) async {
    if (companyId <= 0) return false;

    final session = await getCurrentSession();
    if (session == null) return false;

    final url = (await SharedPreferences.getInstance()).getString('url') ?? '';
    if (url.isEmpty) return false;

    try {
      await ConnectivityService.instance.ensureInternetOrThrow();
      await ConnectivityService.instance.ensureServerReachable(url);

      final updatedSession = SessionModel(
        sessionId: session.sessionId,
        userName: session.userName,
        userLogin: session.userLogin,
        userId: session.userId,
        serverVersion: session.serverVersion,
        userLang: session.userLang,
        partnerId: session.partnerId,
        userTimezone: session.userTimezone,
        companyId: companyId,
        companyName: session.companyName,
        isSystem: session.isSystem,
        version: session.version,
      );

      final prefs = await SharedPreferences.getInstance();
      final db = prefs.getString('database') ?? '';
      final sessionId = prefs.getString('sessionId') ?? '';
      final serverVersion = prefs.getString('serverVersion') ?? '';
      final userLang = prefs.getString('userLang') ?? '';
      final allowedIdStrings = prefs.getStringList('allowed_company_ids') ?? [];
      final allowedCompanies = allowedIdStrings
          .map((idStr) {
            final id = int.tryParse(idStr);
            return id != null && id > 0 ? Company(id: id, name: '') : null;
          })
          .whereType<Company>()
          .toList();
      final odooSession = OdooSession(
        id: sessionId,
        userId: prefs.getInt('userId') ?? 0,
        partnerId: prefs.getInt('partnerId') ?? 0,
        userLogin: prefs.getString('userLogin') ?? '',
        userName: prefs.getString('userName') ?? '',
        userLang: userLang,
        userTz: '',
        isSystem: prefs.getBool('isSystem') ?? false,
        dbName: db,
        serverVersion: serverVersion,
        companyId: prefs.getInt('companyId') ?? 1,
        allowedCompanies: allowedCompanies,
      );

      final OdooClient client = _trackSessionRotation(
          OdooClient(url, sessionId: odooSession, httpClient: ioClient));
      await StorageService().saveSession(updatedSession);

      _client = client;
      _cachedSession = updatedSession;
      _lastAuthTime = DateTime.now();
      ConnectivityService.instance.setCurrentServerUrl(url);
      _onSessionUpdated?.call(updatedSession);

      return true;
    } catch (e) {
      return false;
    }
  }

  /// Update only the selected company in the cached session
  static Future<void> updateCompanySelection({
    required int companyId,
    required List<int> allowedCompanyIds,
  }) async {
    final session = await getCurrentSession();
    if (session == null) return;

    final updated = SessionModel(
      sessionId: session.sessionId,
      userName: session.userName,
      userLogin: session.userLogin,
      userId: session.userId,
      serverVersion: session.serverVersion,
      userLang: session.userLang,
      partnerId: session.partnerId,
      userTimezone: session.userTimezone,
      companyId: companyId,
      companyName: session.companyName,
      isSystem: session.isSystem,
      version: session.version,
    );

    await StorageService().saveSession(updated);
    _cachedSession = updated;
    _onSessionUpdated?.call(updated);
  }

  /// Fetch list of allowed companies for current user
  static Future<List<Map<String, dynamic>>> getAllowedCompaniesList() async {
    final client = await getClientEnsured();
    final session = await getCurrentSession();
    if (session == null || session.userId == null) return [];

    try {
      final result = await client.callKw({
        'model': 'res.users',
        'method': 'read',
        'args': [
          [session.userId],
          ['company_ids'],
        ],
        'kwargs': {},
      });

      if (result is List && result.isNotEmpty) {
        final companyIds =
            (result[0]['company_ids'] as List?)?.cast<int>() ?? [];
        if (companyIds.isEmpty) return [];

        final companies = await client.callKw({
          'model': 'res.company',
          'method': 'search_read',
          'args': [
            [
              ['id', 'in', companyIds],
            ],
          ],
          'kwargs': {
            'fields': ['id', 'name'],
          },
        });

        if (companies is List) {
          return companies.cast<Map<String, dynamic>>();
        }
      }
    } catch (_) {}

    return [];
  }

  /// Returns the active company id from the session, falling back to the `selected_company_id` preference, or null when neither exists.
  static Future<int?> getSelectedCompanyId() async {
    final session = await getCurrentSession();
    if (session?.companyId != null) {
      return session!.companyId;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt('selected_company_id');
    } catch (_) {
      return null;
    }
  }

  /// Returns the enabled company ids from the session, falling back to the `selected_allowed_company_ids` preference, or an empty list.
  static Future<List<int>> getSelectedAllowedCompanyIds() async {
    final session = await getCurrentSession();
    if (session != null && session.allowedCompanyIds.isNotEmpty) {
      return session.allowedCompanyIds;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList('selected_allowed_company_ids') ?? [];
      return raw.map((e) => int.tryParse(e) ?? -1).where((e) => e > 0).toList();
    } catch (_) {
      return [];
    }
  }

  /// Main RPC entry point — injects company_id & allowed_company_ids into context
  static Future<dynamic> callKwWithCompany(
    Map<String, dynamic> payload, {
    int? companyId,
    List<int>? allowedCompanyIds,
  }) async {
    final map = Map<String, dynamic>.from(payload);

    Map<String, dynamic> kwargs = {};
    final rawKwargs = map['kwargs'];
    if (rawKwargs is Map) {
      kwargs = rawKwargs.map((key, value) => MapEntry(key.toString(), value));
    }

    Map<String, dynamic> ctx = {};
    final rawCtx = kwargs['context'];
    if (rawCtx is Map) {
      ctx = rawCtx.map((key, value) => MapEntry(key.toString(), value));
    }
    int? selectedCompany = companyId;
    List<int>? allowed = allowedCompanyIds;

    if (selectedCompany == null || allowed == null) {
      final session = await getCurrentSession();
      selectedCompany ??= session?.companyId ?? await getSelectedCompanyId();
      allowed ??= session?.allowedCompanyIds.isNotEmpty == true
          ? session!.allowedCompanyIds
          : await getSelectedAllowedCompanyIds();
    }

    if (selectedCompany != null) {
      ctx['company_id'] = selectedCompany;

      // Odoo derives env.company from allowed_company_ids[0] (the
      // 'company_id' context key is ignored), so the selected company must
      // come first or new records get stamped with another company.
      ctx['allowed_company_ids'] = <int>{selectedCompany, ...allowed}.toList();
    }

    kwargs['context'] = ctx;
    map['kwargs'] = kwargs;

    return callWithSession((client) => _callKwCompat(client, map));
  }

  /// Runs `call_kw` after adapting the payload to this server's schema.
  static Future<dynamic> _callKwCompat(
      OdooClient client, Map<String, dynamic> payload) async {
    final (adapted, mapResult) = await OdooCompat.adapt(client, payload);
    return mapResult(await client.callKw(adapted));
  }

  /// Fetches the server's version information from `/web/webclient/version_info`.
  static Future<dynamic> callVersion() async {
    return callWithSession((client) async {
      return await client.callRPC(
        '/web/webclient/version_info',
        'call',
        {},
      );
    });
  }

  /// Marks [lastMessageId] as the last message seen in the discuss channel [channelId] (`/discuss/channel/set_last_seen_message`).
  ///
  /// [sync] is passed through to the server.
  static Future<dynamic> callLastSeenMessage({
    required int channelId,
    required int lastMessageId,
    bool sync = false,
  }) async {
    return callWithSession((client) async {
      return await client.callRPC(
        '/discuss/channel/set_last_seen_message',
        'call',
        {
          'channel_id': channelId,
          'last_message_id': lastMessageId,
          'sync': sync,
        },
      );
    });
  }

  /// Calls [method] on [model] through `/web/dataset/call_kw` without injecting the company context or schema adaptation.
  ///
  /// Pass [args] and [kwargs] as for `call_kw`.
  static Future<dynamic> callActivity({
    required String model,
    required String method,
    List<dynamic> args = const [],
    Map<String, dynamic> kwargs = const {},
  }) async {
    return callWithSession((client) async {
      return await client.callRPC(
        '/web/dataset/call_kw',
        'call',
        {
          'model': model,
          'method': method,
          'args': args,
          'kwargs': kwargs,
        },
      );
    });
  }

  /// Calls the mail store endpoint that backs the web client's systray.
  ///
  /// The route and its body changed between releases:
  /// - Odoo 18: `/mail/data` with `systray_get_activities: true` (no
  ///   [fetchParams]).
  /// - Odoo 19: `/mail/data` with `fetch_params: ['systray_get_activities']`.
  /// - Odoo 20: `/mail/data` was removed; the same `fetch_params` body goes to
  ///   `/mail/store`.
  ///
  /// [context] is forwarded in every variant so the server resolves the same
  /// user language, timezone and allowed companies as the web client does.
  static Future<dynamic> callMailData({
    Map<String, dynamic>? context,
    bool systrayGetActivities = true,
    List<String>? fetchParams,
    String route = '/mail/data',
  }) async {
    return callWithSession((client) async {
      final Map<String, dynamic> body = fetchParams != null
          ? {
              'fetch_params': fetchParams,
              if (context != null) 'context': context,
            }
          : {
              'systray_get_activities': systrayGetActivities,
              'context': context ?? {},
            };
      return await client.callRPC(route, 'call', body);
    });
  }

  /// Calls `res.users.systray_get_activities` with [context] to get the per-model activity counts shown in the systray.
  static Future<dynamic> callSystrayActivity({
    required Map<String, dynamic> context,
  }) async {
    return callWithSession((client) async {
      return await client.callRPC(
        '/web/dataset/call_kw',
        'call',
        {
          'model': 'res.users',
          'method': 'systray_get_activities',
          'args': [],
          'kwargs': {
            'context': context,
          },
        },
      );
    });
  }

  /// Requests default values for a new `sale.order` through its `onchange` method.
  ///
  /// Passes [defaultTemplateId] as `default_sale_order_template_id` when given. The context always uses `en_US` as language; the user id falls back to 2 and the allowed company to 1 when the session has none.
  static Future<dynamic> callSaleOnchange({int? defaultTemplateId}) async {
    return callWithSession((client) async {
      return await client.callRPC(
        '/web/dataset/call_kw/sale.order/onchange',
        'call',
        {
          'model': 'sale.order',
          'method': 'onchange',
          'args': [
            [],
            {},
            [],
            {
              'partner_id': {
                'fields': {'display_name': {}},
                'context': {
                  'res_partner_search_mode': 'customer',
                  'show_address': 1,
                  'show_vat': true,
                },
              },
              'sale_order_template_id': {
                'fields': {'display_name': {}}
              },
              'payment_term_id': {
                'fields': {'display_name': {}}
              },
              'validity_date': {},
              'date_order': {},
              'currency_id': {
                'fields': {'display_name': {}}
              },
              'tax_country_id': {
                'fields': {'display_name': {}}
              },
              'company_id': {
                'fields': {'display_name': {}}
              },
              'pricelist_id': {
                'fields': {'display_name': {}}
              },
            },
          ],
          'kwargs': {
            'context': {
              'lang': 'en_US',
              'uid': client.sessionId?.userId ?? 2,
              'allowed_company_ids': client.sessionId?.companyId != null
                  ? [client.sessionId!.companyId]
                  : [1],
              if (defaultTemplateId != null)
                'default_sale_order_template_id': defaultTemplateId,
              'params': {
                'action': 'sales',
                'view_type': 'form',
                'model': 'sale.order',
              },
            },
          },
        },
      );
    });
  }

  /// Re-authenticate using stored credentials, so the server hands out a
  /// session for the company `CompanyProvider` just made the user's default.
  ///
  /// Not used to recover a session the server ended: [callWithSession]
  /// signs out instead. Concurrent callers await this one re-login.
  static Future<bool> refreshSession() {
    final inFlight = _refreshInFlight;
    if (inFlight != null) return inFlight;
    final refresh = _performRefresh().whenComplete(() {
      _refreshInFlight = null;
    });
    _refreshInFlight = refresh;
    return refresh;
  }

  /// Performs the re-login for [refreshSession] using the password stored in secure storage.
  ///
  /// Returns false when there is no session or no stored password; otherwise returns the result of [loginAndSaveSession].
  static Future<bool> _performRefresh() async {
    final current = await getCurrentSession();
    if (current == null) return false;

    final prefs = await SharedPreferences.getInstance();
    final database = prefs.getString('database') ?? '';
    final url = prefs.getString('url') ?? '';
    final userLogin = current.userLogin ?? '';

    final password = await SecureStorageService().getPassword(
      url: url,
      database: database,
      username: userLogin,
    );
    if (password == null || password.isEmpty) return false;

    return await loginAndSaveSession(
      serverUrl: url,
      database: database,
      userLogin: userLogin,
      password: password,
    );
  }

  /// Try to restore browser-style raw session cookie
  static Future<void> initializeFromBrowserSession() async {
    final prefs = await SharedPreferences.getInstance();

    final String? rawSessionId = prefs.getString('odoo_session_id_raw');
    final String? url = prefs.getString('url');
    final String? database = prefs.getString('database');

    if (rawSessionId == null || rawSessionId.isEmpty) {
      return;
    }
    if (url == null || url.isEmpty) {
      return;
    }
    if (database == null || database.isEmpty) {
      return;
    }

    String cleanSessionId = rawSessionId.trim();
    if (cleanSessionId.contains(';')) {
      cleanSessionId = cleanSessionId.split(';').first.trim();
    }
    if (cleanSessionId.contains('=')) {
      cleanSessionId = cleanSessionId.split('=').last.trim();
    }

    final odooSession = OdooSession(
      id: cleanSessionId,
      dbName: database,
      userId: prefs.getInt('userId') ?? 0,
      partnerId: prefs.getInt('partnerId') ?? 0,
      userLogin: prefs.getString('userLogin') ?? '',
      userName: prefs.getString('userName') ?? '',
      userLang: prefs.getString('userLang') ?? 'en_US',
      userTz: prefs.getString('userTimezone') ?? 'UTC',
      isSystem: prefs.getBool('isSystem') ?? false,
      serverVersion: prefs.getString('serverVersion') ?? '',
      companyId: prefs.getInt('companyId') ?? 1,
      allowedCompanies: [],
    );

    // Not closing `_client` here: see clearSessionCache().
    _client = null;

    try {
      _client = _trackSessionRotation(
          OdooClient(url, sessionId: odooSession, httpClient: ioClient));

      _cachedSession = SessionModel(
        sessionId: cleanSessionId,
        userId: odooSession.userId,
        userName: odooSession.userName,
        userLogin: odooSession.userLogin,
        serverVersion: odooSession.serverVersion,
        userLang: odooSession.userLang,
        partnerId: odooSession.partnerId,
        userTimezone: odooSession.userTz,
        companyId: odooSession.companyId,
        companyName: prefs.getString('company_name') ?? 'Company',
        isSystem: odooSession.isSystem,
      );

      _lastAuthTime = DateTime.now();

      ConnectivityService.instance.setCurrentServerUrl(url);
      _onSessionUpdated?.call(_cachedSession!);
    } catch (e) {
      _client = null;
      _cachedSession = null;
    }
  }

  /// Get or (re)create OdooClient — main entry point for most RPC logic
  static Future<OdooClient> getClientEnsured() async {
    final session = await getCurrentSession();
    if (session == null) throw StateError('No session. Login required.');

    final prefs = await SharedPreferences.getInstance();
    final url = prefs.getString('url') ?? '';
    if (prefs.containsKey('odoo_session_id_raw')) {
      await initializeFromBrowserSession();
      if (_client != null) return _client!;
    }
    if (_client != null &&
        _cachedSession != null &&
        _lastAuthTime != null &&
        DateTime.now().difference(_lastAuthTime!) <
            _sessionCacheValidDuration) {
      return _client!;
    }

    try {
      await ConnectivityService.instance.ensureInternetOrThrow();
      await ConnectivityService.instance.ensureServerReachable(url);

      final prefs = await SharedPreferences.getInstance();
      final db = prefs.getString('database') ?? '';
      final sessionId = prefs.getString('sessionId') ?? '';

      // Keep the live client while it still carries the stored session:
      // screens hold on to it, and only that instance hears a rotation.
      final live = _client;
      final liveId = live?.sessionId?.id;
      if (live != null &&
          live.baseURL == url &&
          liveId != null &&
          liveId.isNotEmpty &&
          (liveId == sessionId || liveId == _cachedSession?.sessionId)) {
        _lastAuthTime = DateTime.now();
        return live;
      }

      final serverVersion = prefs.getString('serverVersion') ?? '';
      final userLang = prefs.getString('userLang') ?? '';
      final allowedIdStrings = prefs.getStringList('allowed_company_ids') ?? [];
      final allowedCompanies = allowedIdStrings
          .map((idStr) {
            final id = int.tryParse(idStr);
            return id != null && id > 0 ? Company(id: id, name: '') : null;
          })
          .whereType<Company>()
          .toList();
      final session = OdooSession(
        id: sessionId,
        userId: prefs.getInt('userId') ?? 0,
        partnerId: prefs.getInt('partnerId') ?? 0,
        userLogin: prefs.getString('userLogin') ?? '',
        userName: prefs.getString('userName') ?? '',
        userLang: userLang,
        userTz: '',
        isSystem: prefs.getBool('isSystem') ?? false,
        dbName: db,
        serverVersion: serverVersion,
        companyId: prefs.getInt('companyId') ?? 1,
        allowedCompanies: allowedCompanies,
      );

      final client = _trackSessionRotation(
          OdooClient(url, sessionId: session, httpClient: ioClient));

      _client = client;
      _lastAuthTime = DateTime.now();
      return client;
    } on NoInternetException {
      if (_client != null) return _client!;
      rethrow;
    } on ServerUnreachableException {
      if (_client != null) return _client!;
      rethrow;
    }
  }

  /// Runs [action] with the active session.
  ///
  /// A failure that looks like a dead session is settled by asking the server
  /// ([_sessionStillValid]) rather than by signing in again with the saved
  /// password. A session the user or the server ended (Odoo's Preferences →
  /// Devices → Log out, a password change, `db_name` moving to another
  /// database) has to stay ended, as it does in the browser:
  /// - the session is gone: the app signs out and opens the server screen
  ///   ([onSessionEnded]), and the call throws [SessionEndedException];
  /// - the server cannot be reached, or fails to answer: that error is
  ///   thrown, and the user stays signed in;
  /// - the session holds: the call is retried once.
  static Future<T> callWithSession<T>(
    Future<T> Function(OdooClient client) action,
  ) async {
    final client = await getClientEnsured();
    // Read before the call: odoo_rpc clears the client's id itself when Odoo
    // answers that the session expired.
    final sessionId = client.sessionId?.id ?? '';
    try {
      return await action(client);
    } catch (e) {
      if (e is NoInternetException || e is ServerUnreachableException) rethrow;
      if (!_mayBeEndedSession(e) || sessionId.isEmpty) rethrow;
      final bool alive;
      try {
        alive = await _checkSessionOnce(sessionId);
      } catch (_) {
        // Undecided. A client whose id odoo_rpc has cleared can't be checked
        // again, so the next call builds one from the stored id.
        if (identical(client, _client) &&
            (client.sessionId?.id ?? '').isEmpty) {
          _client = null;
          _lastAuthTime = null;
        }
        rethrow;
      }
      if (!alive) {
        await _endSession();
        throw SessionEndedException();
      }
      if (identical(client, _client) && client.sessionId?.id != sessionId) {
        // Still valid, but the client dropped or replaced its id: build it
        // again from the one the server confirmed.
        await _persistRotatedSessionId(sessionId);
        _client = null;
        _lastAuthTime = null;
      }
      final retry = await getClientEnsured();
      return await action(retry);
    }
  }

  /// Called once the server has ended the active session, to sign the user
  /// out and show the server screen. Registered by the app at start-up.
  static Future<void> Function()? onSessionEnded;

  /// Shared in-flight check, so concurrent failures ask the server once.
  static Future<bool>? _check;

  /// Shared in-flight sign-out, so concurrent failures sign out once.
  static Future<void>? _ending;

  /// Asks the server whether the active session still holds, and signs out
  /// if it does not.
  ///
  /// For moments with no call to fail, such as the app coming back to the
  /// foreground after the user logged the device out in Odoo. An unreachable
  /// server, or no one signed in, changes nothing.
  static Future<void> verifySession() async {
    try {
      if (await getCurrentSession() == null) return;
      final sessionId = await liveSessionId();
      if (sessionId.isEmpty) return;
      if (!await _checkSessionOnce(sessionId)) await _endSession();
    } catch (_) {
      // Unreachable is not ended; the next call will tell.
    }
  }

  /// Whether [e] is what Odoo answers a session it no longer has: its
  /// session-expired fault, or an HTML page where JSON was due (its login
  /// page, or a 404 once `db_name` has moved the server to another database).
  static bool _mayBeEndedSession(Object e) =>
      e is OdooSessionExpiredException ||
      e is FormatException ||
      _isAuthError(e);

  static Future<bool> _checkSessionOnce(String sessionId) => _check ??=
      _sessionStillValid(sessionId).whenComplete(() => _check = null);

  /// Whether [sessionId] is still the signed-in user's session.
  static Future<bool> _sessionStillValid(String sessionId) async {
    final prefs = await SharedPreferences.getInstance();
    return isServerSessionAlive(
      url: prefs.getString('url') ?? '',
      sessionId: sessionId,
      userId: (await getCurrentSession())?.userId,
    );
  }

  /// Asks Odoo at [url] who [sessionId] belongs to: true only when it is
  /// still [userId]'s live session.
  ///
  /// False only when Odoo itself says the session is gone: its
  /// session-expired fault, another uid, or a 404 for a database it no longer
  /// serves. Throws when that can't be told: the server cannot be reached, a
  /// proxy or Wi-Fi login page answers in its place, or Odoo reports a fault
  /// of its own.
  static Future<bool> isServerSessionAlive({
    required String url,
    required String sessionId,
    required int? userId,
  }) async {
    if (url.isEmpty || sessionId.isEmpty) return false;
    final server = Uri.parse(Uri.parse(url).origin);
    var response = await _askForSession(server, sessionId);
    if (response.statusCode == 404) {
      // Odoo 16 and later also answer 404 while PostgreSQL is down. Asked
      // again after the health check, in case it came back in between.
      await _checkDatabaseServer(server);
      response = await _askForSession(server, sessionId);
      if (response.statusCode == 404) return false;
    }
    if (response.statusCode != 200) throw _serverFailed();

    dynamic answer;
    try {
      answer = jsonDecode(response.body);
    } on FormatException {
      throw _serverFailed();
    }
    final error = answer is Map ? answer['error'] : null;
    if (error is Map && (error['code'] == 100 || error['code'] == 404)) {
      return false;
    }
    final result = answer is Map ? answer['result'] : null;
    if (result is! Map) throw _serverFailed();
    final uid = result['uid'];
    return uid is int && uid > 0 && uid == userId;
  }

  static Future<http.Response> _askForSession(Uri server, String sessionId) =>
      ioClient
          .post(
            server.replace(path: '/web/session/get_session_info'),
            headers: {
              'Content-Type': 'application/json',
              'Cookie': 'session_id=$sessionId',
              ...skipSessionRotationHeader,
            },
            body: jsonEncode({
              'jsonrpc': '2.0',
              'method': 'call',
              'params': <String, dynamic>{},
            }),
          )
          .timeout(const Duration(seconds: 30));

  /// Throws while Odoo at [server] reports that it can't reach PostgreSQL.
  ///
  /// Odoo 15 and older have no health page (404), but they end the session
  /// themselves in that case.
  static Future<void> _checkDatabaseServer(Uri server) async {
    final health = await ioClient
        .get(server.replace(
          path: '/web/health',
          queryParameters: const {'db_server_status': '1'},
        ))
        .timeout(const Duration(seconds: 30));
    if (health.statusCode != 200 && health.statusCode != 404) {
      throw _serverFailed();
    }
  }

  static ServerUnreachableException _serverFailed() =>
      ServerUnreachableException(
        'Unable to connect to the server. It may be offline or restarting.',
      );

  /// An [OdooSession] carrying only what a request needs: its id.
  static OdooSession _bareSession(String sessionId, String database) =>
      OdooSession(
        id: sessionId,
        userId: 0,
        partnerId: 0,
        userLogin: '',
        userName: '',
        userLang: '',
        userTz: '',
        isSystem: false,
        dbName: database,
        serverVersion: '',
        companyId: 0,
        allowedCompanies: const [],
      );

  static Future<void> _endSession() {
    return _ending ??= Future(() async {
      await onSessionEnded?.call();
    }).whenComplete(() => _ending = null);
  }

  /// Ends [sessionId] on the server at [url]. Best effort: the local sign-out
  /// is what signs the user out, so this never throws.
  static Future<void> endServerSession({
    required String url,
    required String database,
    required String sessionId,
  }) async {
    if (url.isEmpty || sessionId.isEmpty) return;
    // Not closed afterwards: it wraps the shared `ioClient`.
    final client = OdooClient(
      url,
      sessionId: _bareSession(sessionId, database),
      httpClient: ioClient,
    );
    try {
      await client.destroySession().timeout(const Duration(seconds: 10));
    } catch (_) {}
  }

  /// The id the server accepts for the active session now: the live
  /// client's when it belongs to the stored account, else the stored one.
  static Future<String> liveSessionId() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString('sessionId') ?? '';
    final client = _client;
    final live = client?.sessionId;
    String origin;
    try {
      origin = Uri.parse(prefs.getString('url') ?? '').origin;
    } catch (_) {
      origin = '';
    }
    if (client != null &&
        live != null &&
        live.id.isNotEmpty &&
        client.baseURL == origin &&
        live.userId == prefs.getInt('userId')) {
      return live.id;
    }
    return stored;
  }

  /// Alias → callKwWithCompany (most common usage)
  static Future<dynamic> safeCallKw(Map<String, dynamic> payload) {
    return callKwWithCompany(payload);
  }

  /// Low-level call without automatic company context injection
  static Future<dynamic> safeCallKwWithoutCompany(
    Map<String, dynamic> payload,
  ) {
    return callWithSession((client) => _callKwCompat(client, payload));
  }
}
