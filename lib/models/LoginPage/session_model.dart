/// Represents an authenticated user session.
///
/// Contains user details, company information,
/// server metadata, and session configuration.
class SessionModel {
  /// Display name of the user (`res.users.name`), or `null` if unknown.
  final String? userName;
  /// Login of the user (`res.users.login`), or `null` if unknown.
  final String? userLogin;
  /// Database id of the `res.users` record, or `null` if unknown.
  final int? userId;
  /// Odoo session id (the `session_id` cookie value) used to authenticate RPC calls.
  final String sessionId;
  /// Full server version string reported by Odoo (for example `18.0`), or `null` if unknown.
  final String? serverVersion;
  /// Language code of the user (for example `en_US`), or `null` if unknown.
  final String? userLang;
  /// Database id of the user's `res.partner`, or `null` if unknown.
  final int? partnerId;
  /// Timezone name of the user (for example `Asia/Kolkata`), or `null` if unknown.
  final String? userTimezone;
  /// Id of the company (`res.company`) currently active for the session, or `null` if unknown.
  final int? companyId;
  /// Name of the active company, or `null` if unknown.
  final String? companyName;
  /// Whether the user belongs to `base.group_system` (Settings administrator).
  final bool isSystem;
  /// Major Odoo server version (for example `18`), or `null` if unknown.
  final int? version;
  /// Ids of the companies enabled for this session (the company switcher selection).
  final List<int> allowedCompanyIds;

  /// Creates a [SessionModel] instance.
  ///
  /// The [sessionId] is required as it represents
  /// the active authenticated session.
  SessionModel({
    required this.sessionId,
    this.userName,
    this.userLogin,
    this.userId,
    this.serverVersion,
    this.userLang,
    this.partnerId,
    this.userTimezone,
    this.companyId,
    this.companyName,
    this.isSystem = false,
    this.version,
    this.allowedCompanyIds = const [],
  });

  /// The same session under a new id, e.g. after the server rotated it.
  SessionModel withSessionId(String newSessionId) => SessionModel(
        sessionId: newSessionId,
        userName: userName,
        userLogin: userLogin,
        userId: userId,
        serverVersion: serverVersion,
        userLang: userLang,
        partnerId: partnerId,
        userTimezone: userTimezone,
        companyId: companyId,
        companyName: companyName,
        isSystem: isSystem,
        version: version,
        allowedCompanyIds: allowedCompanyIds,
      );
}
