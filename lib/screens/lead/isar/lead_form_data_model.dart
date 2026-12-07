import 'package:isar_community/isar.dart';

part 'lead_form_data_model.g.dart';

/// A local Isar collection model that represents a CRM Lead form.
///
/// This model is used for offline caching and local storage of lead data
/// fetched from the Odoo backend.
///
/// It maps Odoo lead fields into a structured Dart object and
/// provides a [fromJson] factory constructor to safely parse API responses.
///
/// ### Key Features:
/// - Stores relational fields (many2one) as both `Id` and `Name`
/// - Stores many2many fields like `tag_ids` as a list of integers
/// - Provides safe type conversion helpers for null-safe parsing
/// - Designed for offline-first architecture using Isar database
///
/// ### Notes:
/// - `id` is the local Isar auto-increment primary key.
/// - `leadId` refers to the actual Odoo lead ID.
/// - Relational fields like `user_id`, `stage_id`, etc. are parsed
///   into separate `Id` and `Name` properties for easier UI usage.
/// - Date fields are stored as `String` to match backend format.
@collection
class LeadFormDataModel {
  LeadFormDataModel();

  /// Local Isar auto-increment primary key.
  Id id = Isar.autoIncrement;

  /// Odoo `crm.lead` record id (`id`).
  int? leadId;
  /// Lead or opportunity name (`name`).
  String? name;
  /// Record type (`type`): `lead` or `opportunity`.
  String? type;
  /// Phone number (`phone`).
  String? phone;
  /// Mobile number; not populated by [LeadFormDataModel.fromJson].
  String? mobile;
  /// Contact email address (`email_from`).
  String? emailFrom;
  /// City (`city`).
  String? city;
  /// Street address (`street`).
  String? street;
  /// Postal code (`zip`).
  String? zip;
  /// Website (`website`).
  String? website;
  /// Contact person name (`contact_name`).
  String? contactName;
  /// Contact job position (`function`).
  String? jobPosition;
  /// Internal notes (`description`).
  String? description;
  /// Referral text (`referred`).
  String? referred;
  /// Expected revenue (`expected_revenue`).
  double? expectedRevenue;
  /// Success probability in percent (`probability`).
  double? probability;

  /// Ids of the tags (`tag_ids`) on the record.
  List<int> tagIds = [];

  /// Id of the salesperson, taken from `user_id`.
  int? userId;
  /// Display name of the salesperson, taken from `user_id`.
  String? userName;

  /// Id of the customer, taken from `partner_id`.
  int? partnerId;
  /// Display name of the customer, taken from `partner_id`.
  String? partnerName;

  /// Id of the pipeline stage, taken from `stage_id`.
  int? stageId;
  /// Display name of the pipeline stage, taken from `stage_id`.
  String? stageName;

  /// Id of the sales team, taken from `team_id`.
  int? teamId;
  /// Display name of the sales team, taken from `team_id`.
  String? teamName;

  /// Id of the marketing campaign, taken from `campaign_id`.
  int? campaignId;
  /// Display name of the marketing campaign, taken from `campaign_id`.
  String? campaignName;

  /// Id of the marketing medium, taken from `medium_id`.
  int? mediumId;
  /// Display name of the marketing medium, taken from `medium_id`.
  String? mediumName;

  /// Id of the marketing source, taken from `source_id`.
  int? sourceId;
  /// Display name of the marketing source, taken from `source_id`.
  String? sourceName;

  /// Id of the country, taken from `country_id`.
  int? countryId;
  /// Display name of the country, taken from `country_id`.
  String? countryName;

  /// Id of the state, taken from `state_id`.
  int? stateId;
  /// Display name of the state, taken from `state_id`.
  String? stateName;

  /// Id of the company, taken from `company_id`.
  int? companyId;
  /// Display name of the company, taken from `company_id`.
  String? companyName;

  /// Date the record was assigned (`date_open`), as sent by Odoo.
  String? dateOpen;
  /// Date the record was closed (`date_closed`), as sent by Odoo.
  String? dateClosed;
  /// Expected closing date (`date_deadline`), as sent by Odoo.
  String? deadline;
  /// Days to assign (`day_open`), kept as text.
  String? dayOpen;
  /// Days to close (`day_close`), kept as text.
  String? dayClose;
  /// Whether the record is active; `false` for an archived record.
  bool? active;

  /// Creates a [LeadFormDataModel] instance from a JSON map
  /// received from Odoo RPC response.
  ///
  /// Handles:
  /// - Safe string parsing
  /// - Safe numeric conversion
  /// - Many2one relational fields
  /// - Many2many tag fields
  factory LeadFormDataModel.fromJson(Map<String, dynamic> json) {
    return LeadFormDataModel()
      ..leadId = _asInt(json['id'])
      ..name = _asString(json['name'])
      ..type = json['type']
      ..phone = _asString(json['phone'])
      ..emailFrom = _asString(json['email_from'])
      ..city = _asString(json['city'])
      ..street = _asString(json['street'])
      ..zip = _asString(json['zip'])
      ..website = _asString(json['website'])
      ..contactName = _asString(json['contact_name'])
      ..jobPosition = _asString(json['function'])
      ..description = _asString(json['description'])
      ..referred = _asString(json['referred'])
      ..expectedRevenue = _asDouble(json['expected_revenue'])
      ..probability = _asDouble(json['probability'])
      ..tagIds = _getIdList(json['tag_ids'])
      ..userId = _getId(json['user_id'])
      ..userName = _getName(json['user_id'])
      ..partnerId = _getId(json['partner_id'])
      ..partnerName = _getName(json['partner_id'])
      ..stageId = _getId(json['stage_id'])
      ..stageName = _getName(json['stage_id'])
      ..teamId = _getId(json['team_id'])
      ..teamName = _getName(json['team_id'])
      ..campaignId = _getId(json['campaign_id'])
      ..campaignName = _getName(json['campaign_id'])
      ..mediumId = _getId(json['medium_id'])
      ..mediumName = _getName(json['medium_id'])
      ..sourceId = _getId(json['source_id'])
      ..sourceName = _getName(json['source_id'])
      ..countryId = _getId(json['country_id'])
      ..countryName = _getName(json['country_id'])
      ..stateId = _getId(json['state_id'])
      ..stateName = _getName(json['state_id'])
      ..companyId = _getId(json['company_id'])
      ..companyName = _getName(json['company_id'])
      ..dateOpen = _asString(json['date_open'])
      ..dateClosed = _asString(json['date_closed'])
      ..deadline = _asString(json['date_deadline'])
      ..dayOpen = _asString(json['day_open'])
      ..dayClose = _asString(json['day_close'])
      ..active = json['active'] == true;
  }

  /// Returns [val] trimmed when it is a non-blank string, otherwise `null`.
  static String? _asString(dynamic val) {
    if (val is String && val.trim().isNotEmpty) return val.trim();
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

  /// Returns the integer ids of a many2many [val], or an empty list when it is not a list.
  static List<int> _getIdList(dynamic val) {
    if (val is List) return val.whereType<int>().toList();
    return [];
  }

  /// Returns the id of a many2one [val] in Odoo's `[id, name]` form, or `null` when unset.
  static int? _getId(dynamic val) {
    if (val is List && val.isNotEmpty && val[0] is int) return val[0];
    return null;
  }

  /// Returns the trimmed display name of a many2one [val] in `[id, name]` form, or `null` when unset.
  static String? _getName(dynamic val) {
    if (val is List && val.length > 1 && val[1] is String) {
      return val[1].trim();
    }
    return null;
  }
}
