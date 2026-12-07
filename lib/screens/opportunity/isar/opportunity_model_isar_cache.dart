import 'package:isar_community/isar.dart';

part 'opportunity_model_isar_cache.g.dart';

/// A `crm.lead` opportunity cached in Isar for offline use of the opportunity list.
///
/// [fromJson] maps a `search_read` row: many2one fields (`[id, name]`) are split
/// into an id and a name field, many2many fields become id lists, and values
/// Odoo returns as `false` become null.
@collection
class OpportunityModelIsarCache {
  OpportunityModelIsarCache();

   /// Local Isar primary key, auto-incremented.
   Id id = Isar.autoIncrement;
  /// Server id of the `crm.lead` (`id`).
  int? serverId;
  /// Opportunity title (`name`).
  String? name;
  /// Contact phone (`phone`).
  String? phone;
  /// Contact mobile (`mobile`), falling back to `phone` when absent.
  String? mobile;
  /// Contact email (`email_from`).
  String? emailFrom;
  /// City (`city`).
  String? city;

  /// Id of the sales team (`team_id`).
  int? teamId;
  /// Name of the sales team.
  String? teamName;

  /// Id of the country (`country_id`).
  int? countryId;
  /// Name of the country.
  String? countryName;

  /// Id of the salesperson (`user_id`).
  int? userId;
  /// Name of the salesperson.
  String? userName;

  /// Probability of winning in percent (`probability`).
  double? probability;

  /// Id of the customer (`partner_id`).
  int? partnerId;
  /// Name of the customer.
  String? partnerName;

  /// Priority value (`priority`), a selection key such as `0`..`3`.
  String? priority;
  /// Ids of the `crm.tag` records (`tag_ids`); empty when none.
  List<int>? tagIds;
  /// Assignment date (`date_open`).
  DateTime? dateOpen;
  /// Closing date (`date_closed`).
  DateTime? dateClosed;
  /// Deadline of the next activity (`activity_date_deadline`).
  DateTime? activityDateDeadline;
  /// Ids of the related `mail.activity` records (`activity_ids`); empty when none.
  List<int>? activityIds;

  /// Id of the next activity's type (`activity_type_id`).
  int? activityTypeId;
  /// Name of the next activity's type.
  String? activityTypeName;

  /// State of the next activity (`activity_state`): `overdue`, `today` or `planned`.
  String? activityState;

  /// Id of the user assigned to the next activity (`activity_user_id`).
  int? activityUserId;
  /// Name of the user assigned to the next activity.
  String? activityUserName;

  /// Expected revenue (`expected_revenue`).
  double? expectedRevenue;
  /// Prorated revenue (`prorated_revenue`).
  double? proratedRevenue;
  /// Internal notes (`description`).
  String? description;
  /// Name of the contact person (`contact_name`).
  String? contactName;
  /// Whether the record is active (`active`); false when archived.
  bool? active;
  /// Record type (`type`): `lead` or `opportunity`.
  String? type;
  /// Creation date (`create_date`).
  DateTime? createDate;

  /// Id of the pipeline stage (`stage_id`).
  int? stageId;
  /// Name of the pipeline stage.
  String? stageName;

  /// Days to close (`day_close`).
  double? dayClose;
  /// Expected monthly recurring revenue (`recurring_revenue_monthly`).
  double? recurringRevenueMonthly;
  /// Prorated monthly recurring revenue (`recurring_revenue_monthly_prorated`).
  double? recurringRevenueMonthlyProrated;
  /// Prorated recurring revenue (`recurring_revenue_prorated`).
  double? recurringRevenueProrated;
  /// Recurring revenue (`recurring_revenue`).
  double? recurringRevenue;
  /// Expected closing date (`date_deadline`).
  DateTime? dateDeadline;

  /// Value-indexed field meant for local text search; [fromJson] does not set it and nothing currently reads it.
  @Index(type: IndexType.value)
  String? searchKey;

  /// Creates an [OpportunityModelIsarCache] instance from a JSON map.
  ///
  /// This factory constructor maps server-side JSON fields to local fields,
  /// converting types safely and handling optional/nullable values. It also
  /// extracts IDs and names from relational fields provided as `[id, name]` lists.
  ///
  /// Example JSON:
  /// ```json
  /// {
  ///   "id": 1,
  ///   "name": "Big Deal",
  ///   "phone": "1234567890",
  ///   "country_id": [100, "India"],
  ///   "team_id": [10, "Sales Team A"]
  /// }
  /// ```
  factory OpportunityModelIsarCache.fromJson(Map<String, dynamic> json) {
    return OpportunityModelIsarCache()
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

  /// Returns [val] when it is a non-empty string, otherwise null.
  static String? _asString(dynamic val) {
    if (val is String && val.isNotEmpty) return val;
    return null;
  }

  /// Returns [val] when it is an int, otherwise null.
  static int? _asInt(dynamic val) {
    if (val is int) return val;
    return null;
  }

  /// Returns [val] as a double when it is a number, otherwise null.
  static double? _asDouble(dynamic val) {
    if (val is num) return val.toDouble();
    return null;
  }

  /// Parses [val] as a date-time string, returning null when it is not a valid non-empty string.
  static DateTime? _parseDate(dynamic val) {
    if (val is String && val.isNotEmpty) {
      return DateTime.tryParse(val);
    }
    return null;
  }

  /// Returns the integer ids in the list [val]; empty when it is not a list.
  static List<int> _getIdList(dynamic val) {
    if (val is List) return val.whereType<int>().toList();
    return [];
  }

  /// Returns the id (first element) of a `[id, name]` many2one value, or null.
  static int? _getId(dynamic val) {
    if (val is List && val.isNotEmpty && val[0] is int) {
      return val[0];
    }
    return null;
  }

  /// Returns the name (second element) of a `[id, name]` many2one value, or null.
  static String? _getName(dynamic val) {
    if (val is List && val.length > 1 && val[1] is String) {
      return val[1];
    }
    return null;
  }
}
