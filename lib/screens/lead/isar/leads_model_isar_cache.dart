import 'package:isar_community/isar.dart';

part 'leads_model_isar_cache.g.dart';

/// Isar collection used for caching CRM Leads locally.
///
/// This model represents a lightweight cached version of CRM leads
/// fetched from the Odoo backend. It is optimized for:
///
/// - Offline access
/// - Fast listing & searching
/// - Lead dashboard rendering
/// - Filtering & sorting operations
///
/// ### Design Notes:
/// - `id` → Local Isar auto-increment primary key
/// - `serverId` → Actual Odoo lead ID
/// - Many2one fields are split into `Id` and `Name`
/// - Many2many fields are stored as `List<int>`
/// - Date fields are stored as `DateTime`
/// - `searchKey` is indexed for fast local search
@collection
class LeadsModelIsarCache {
  LeadsModelIsarCache();

  /// Local Isar auto-increment primary key.
  Id id = Isar.autoIncrement;

  /// Odoo `crm.lead` record id (`id`).
  int? serverId;
  /// Lead or opportunity name (`name`).
  String? name;
  /// Phone number (`phone`).
  String? phone;
  /// Mobile number (`mobile`), falling back to `phone` when Odoo sends none.
  String? mobile;
  /// Contact email address (`email_from`).
  String? emailFrom;
  /// City (`city`).
  String? city;

  /// Id of the sales team, taken from `team_id`.
  int? teamId;
  /// Display name of the sales team, taken from `team_id`.
  String? teamName;

  /// Id of the country, taken from `country_id`.
  int? countryId;
  /// Display name of the country, taken from `country_id`.
  String? countryName;

  /// Id of the salesperson, taken from `user_id`.
  int? userId;
  /// Display name of the salesperson, taken from `user_id`.
  String? userName;

  /// Success probability in percent (`probability`).
  double? probability;

  /// Id of the customer, taken from `partner_id`.
  int? partnerId;
  /// Display name of the customer, taken from `partner_id`.
  String? partnerName;

  /// Priority star value (`priority`), kept as Odoo's selection key.
  String? priority;
  /// Ids of the tags (`tag_ids`) on the record.
  List<int>? tagIds;
  /// Date the record was assigned (`date_open`).
  DateTime? dateOpen;
  /// Date the record was closed (`date_closed`).
  DateTime? dateClosed;
  /// Deadline of the next activity (`activity_date_deadline`).
  DateTime? activityDateDeadline;
  /// Ids of the record's activities (`activity_ids`).
  List<int>? activityIds;

  /// Id of the next activity's type, taken from `activity_type_id`.
  int? activityTypeId;
  /// Display name of the next activity's type, taken from `activity_type_id`.
  String? activityTypeName;

  /// Deadline state of the next activity (`activity_state`), for example `overdue`, `today` or `planned`.
  String? activityState;

  /// Id of the user the next activity is assigned to, taken from `activity_user_id`.
  int? activityUserId;
  /// Display name of the user the next activity is assigned to, taken from `activity_user_id`.
  String? activityUserName;

  /// Expected revenue (`expected_revenue`).
  double? expectedRevenue;
  /// Prorated revenue (`prorated_revenue`).
  double? proratedRevenue;
  /// Internal notes (`description`).
  String? description;
  /// Contact person name (`contact_name`).
  String? contactName;
  /// Whether the record is active; `false` for an archived record.
  bool? active;
  /// Record type (`type`): `lead` or `opportunity`.
  String? type;
  /// Creation date (`create_date`).
  DateTime? createDate;

  /// Id of the pipeline stage, taken from `stage_id`.
  int? stageId;
  /// Display name of the pipeline stage, taken from `stage_id`.
  String? stageName;

  /// Days to close (`day_close`).
  double? dayClose;
  /// Expected monthly recurring revenue (`recurring_revenue_monthly`).
  double? recurringRevenueMonthly;
  /// Prorated monthly recurring revenue (`recurring_revenue_monthly_prorated`).
  double? recurringRevenueMonthlyProrated;
  /// Prorated recurring revenue (`recurring_revenue_prorated`).
  double? recurringRevenueProrated;
  /// Expected recurring revenue (`recurring_revenue`).
  double? recurringRevenue;
  /// Expected closing date (`date_deadline`).
  DateTime? dateDeadline;

  /// Text key indexed for local search. Not populated by [LeadsModelIsarCache.fromJson], and nothing else in the app sets it.
  @Index(type: IndexType.value)
  String? searchKey;

  /// Creates a [LeadsModelIsarCache] instance from Odoo JSON response.
  ///
  /// Handles:
  /// - Safe parsing of primitives
  /// - Many2one field extraction
  /// - Many2many ID lists
  /// - Date parsing
  /// - Null safety
  factory LeadsModelIsarCache.fromJson(Map<String, dynamic> json) {
    return LeadsModelIsarCache()
      ..serverId = _asInt(json['id'])
      ..name = _asString(json['name'])
      ..phone = _asString(json['phone'])
      ..mobile = _asString(json['mobile'] ?? json['phone'])
      ..emailFrom = _asString(json['email_from'])
      ..city = _asString(json['city'])
      ..countryId = _getId(json['country_id'])
      ..countryName = _getName(json['country_id'])
      ..teamId = _getId(json['team_id'])
      ..teamName = _getName(json['team_id'])
      ..userId = _getId(json['user_id'])
      ..userName = _getName(json['user_id'])
      ..probability = _asDouble(json['probability'])
      ..partnerId = _getId(json['partner_id'])
      ..partnerName = _getName(json['partner_id'])
      ..priority = _asString(json['priority'])
      ..tagIds = _getIdList(json['tag_ids'])
      ..dateOpen = _parseDate(json['date_open'])
      ..dateClosed = _parseDate(json['date_closed'])
      ..activityDateDeadline = _parseDate(json['activity_date_deadline'])
      ..activityIds = _getIdList(json['activity_ids'])
      ..activityTypeId = _getId(json['activity_type_id'])
      ..activityTypeName = _getName(json['activity_type_id'])
      ..activityState = _asString(json['activity_state'])
      ..activityUserId = _getId(json['activity_user_id'])
      ..activityUserName = _getName(json['activity_user_id'])
      ..expectedRevenue = _asDouble(json['expected_revenue'])
      ..proratedRevenue = _asDouble(json['prorated_revenue'])
      ..description = _asString(json['description'])
      ..contactName = _asString(json['contact_name'])
      ..active = json['active'] == true
      ..type = _asString(json['type'])
      ..createDate = _parseDate(json['create_date'])
      ..stageId = _getId(json['stage_id'])
      ..stageName = _getName(json['stage_id'])
      ..dayClose = _asDouble(json['day_close'])
      ..recurringRevenueMonthly = _asDouble(json['recurring_revenue_monthly'])
      ..recurringRevenueMonthlyProrated =
          _asDouble(json['recurring_revenue_monthly_prorated'])
      ..recurringRevenueProrated = _asDouble(json['recurring_revenue_prorated'])
      ..recurringRevenue = _asDouble(json['recurring_revenue'])
      ..dateDeadline = _parseDate(json['date_deadline']);
  }

  /// Returns [val] when it is a non-empty string, otherwise `null`.
  static String? _asString(dynamic val) {
    if (val is String && val.isNotEmpty) return val;
    return null;
  }

  /// Returns [val] when it is an `int`, otherwise `null`.
  static int? _asInt(dynamic val) {
    if (val is int) return val;
    return null;
  }

  /// Returns [val] as a `double` when it is numeric, otherwise `null`.
  static double? _asDouble(dynamic val) {
    if (val is num) return val.toDouble();
    return null;
  }

  /// Parses an ISO date string [val] into a [DateTime], or returns `null` when it is missing or invalid.
  static DateTime? _parseDate(dynamic val) {
    if (val is String && val.isNotEmpty) {
      return DateTime.tryParse(val);
    }
    return null;
  }

  /// Returns the integer ids of a many2many [val], or an empty list when it is not a list.
  static List<int> _getIdList(dynamic val) {
    if (val is List) return val.whereType<int>().toList();
    return [];
  }

  /// Returns the id of a many2one [val] in Odoo's `[id, name]` form, or `null` when unset.
  static int? _getId(dynamic val) {
    if (val is List && val.isNotEmpty && val[0] is int) {
      return val[0];
    }
    return null;
  }

  /// Returns the display name of a many2one [val] in `[id, name]` form, or `null` when unset.
  static String? _getName(dynamic val) {
    if (val is List && val.length > 1 && val[1] is String) {
      return val[1];
    }
    return null;
  }
}
