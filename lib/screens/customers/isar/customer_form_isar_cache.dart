import 'package:isar_community/isar.dart';

part 'customer_form_isar_cache.g.dart';

/// Local Isar database cache model for storing customer form data.
///
/// This collection mirrors the Odoo `res.partner` model structure
/// and is used for:
/// - Offline access
/// - Faster local reads
/// - Reduced API calls
/// - Search optimization
///
/// The model supports:
/// - Basic contact information
/// - Address details
/// - Company & relationship data
/// - Activity tracking metadata
/// - Geolocation coordinates
///
/// Indexed fields:
/// - [searchServerId] for efficient lookup by server ID.
@collection
class CustomerFormIsarCache {
  /// Creates an empty [CustomerFormIsarCache] instance.
  ///
  /// Typically used internally when mapping JSON
  /// response data from the server.
  CustomerFormIsarCache();

  /// Local auto-incremented Isar primary key.
  Id id = Isar.autoIncrement;
  /// Odoo `res.partner` record id (`id`); null for a record not yet synced.
  int? serverId;
  /// Partner display name (`name`).
  String? name;
  /// Email address (`email`); null when empty on the server.
  String? email;
  /// Landline number (`phone`).
  String? phone;
  /// Mobile number (`mobile`).
  String? mobile;
  /// Website URL (`website`).
  String? website;
  /// Language code of the partner (`lang`), e.g. `en_US`.
  String? lang;

  /// First street line of the address (`street`).
  String? street;
  /// Second street line of the address (`street2`).
  String? street2;
  /// Postal code (`zip`).
  String? zip;
  /// City name (`city`).
  String? city;

  /// Odoo `res.country.state` id from the `state_id` many2one.
  int? stateId;
  /// Display name of the state taken from the `state_id` many2one.
  String? stateName;

  /// Odoo `res.country` id from the `country_id` many2one.
  int? countryId;
  /// Display name of the country taken from the `country_id` many2one.
  String? countryName;

  /// Ids of the `res.partner.category` tags (`category_id` many2many); empty when none.
  List<int>? categoryIds;

  /// Either `person` or `company` (`company_type`).
  String? companyType;
  /// Free-text company name typed on a contact (`company_name`).
  String? companyName;

  /// Number of calendar meetings linked to the partner (`meeting_count`).
  int? meetingCount;
  /// Number of CRM opportunities linked to the partner (`opportunity_count`).
  int? opportunityCount;
  /// Number of sale orders linked to the partner (`sale_order_count`).
  int? saleOrderCount;

  /// Id of the related company record (`company_id` many2one, `res.company`).
  int? companyId;
  /// Display name of the related company from the `company_id` many2one.
  String? companyNameFromId;

  /// Id of the commercial entity for this contact (`commercial_partner_id`).
  int? commercialPartnerId;
  /// Display name of the commercial entity (`commercial_partner_id`).
  String? commercialPartnerName;

  /// Job title of a contact (`function`).
  String? jobPosition;
  /// Whether the partner is a company rather than an individual (`is_company`).
  bool? isCompany;

  /// Odoo customer rank (`customer_rank`); greater than zero means the partner is a customer.
  int? customerRank;
  /// Odoo vendor rank (`supplier_rank`); greater than zero means the partner is a vendor.
  int? supplierRank;

  /// Whether the record is active (`active`); false means archived.
  bool? active;

  /// Deadline of the next activity (`activity_date_deadline`) as an Odoo date string.
  String? activityDateDeadline;
  /// Ids of the `mail.activity` records scheduled on the partner (`activity_ids`).
  List<int>? activityIds;

  /// Id of the next activity's type (`activity_type_id` many2one).
  int? activityTypeId;
  /// Display name of the next activity's type.
  String? activityTypeName;

  /// Id of the user assigned to the next activity (`activity_user_id`).
  int? activityUserId;
  /// Display name of the user assigned to the next activity.
  String? activityUserName;

  /// Activity status of the partner (`activity_state`): `overdue`, `today` or `planned`.
  String? activityState;
  /// Summary line of the next activity (`activity_summary`).
  String? activitySummary;
  /// Icon name of the next activity's type (`activity_type_icon`).
  String? activityTypeIcon;

  /// Id of the parent company/contact (`parent_id` many2one).
  int? parentId;
  /// Display name of the parent contact from the `parent_id` many2one.
  String? parentName;

  /// Id of the salesperson responsible for the partner (`user_id` many2one).
  int? userId;
  /// Display name of the salesperson from the `user_id` many2one.
  String? userName;

  /// Address type (`type`): `contact`, `invoice`, `delivery`, `other`, etc.
  String? type;
  /// Internal reference (`ref`).
  String? ref;
  /// Company registry number such as a tax or registration id (`company_registry`).
  String? companyRegistry;

  /// Id of the partner's industry (`industry_id` many2one, `res.partner.industry`).
  int? industryId;
  /// Display name of the industry from the `industry_id` many2one.
  String? industryName;

  /// Latitude in degrees of the partner address (`partner_latitude`).
  double? partnerLatitude;
  /// Longitude in degrees of the partner address (`partner_longitude`).
  double? partnerLongitude;

  /// Internal notes on the partner (`comment`).
  String? comment;

  /// Indexed copy of [serverId] used for fast search queries.
  ///
  /// This improves lookup performance when syncing
  /// with the backend server.
  @Index(type: IndexType.value)
  int? searchServerId;

  /// Creates a [CustomerFormIsarCache] instance from
  /// a JSON response returned by the Odoo backend.
  ///
  /// Handles:
  /// - Null safety
  /// - Type conversions
  /// - Many2one field extraction (ID + Name)
  /// - Many2many ID list parsing
  ///
  /// Ensures safe mapping to prevent runtime type errors.
  factory CustomerFormIsarCache.fromJson(Map<String, dynamic> json) {
    return CustomerFormIsarCache()
      ..serverId = _asInt(json['id'])
      ..name = _asString(json['name'])
      ..email = _asString(json['email'])
      ..phone = _asString(json['phone'])
      ..mobile = _asString(json['mobile'])
      ..website = _asString(json['website'])
      ..lang = _asString(json['lang'])
      ..street = _asString(json['street'])
      ..street2 = _asString(json['street2'])
      ..zip = _asString(json['zip'])
      ..city = _asString(json['city'])
      ..stateId = _getId(json['state_id'])
      ..stateName = _getName(json['state_id'])
      ..countryId = _getId(json['country_id'])
      ..countryName = _getName(json['country_id'])
      ..categoryIds = _getIdList(json['category_id'])
      ..companyType = _asString(json['company_type'])
      ..companyName = _asString(json['company_name'])
      ..meetingCount = _asInt(json['meeting_count'])
      ..opportunityCount = _asInt(json['opportunity_count'])
      ..saleOrderCount = _asInt(json['sale_order_count'])
      ..companyId = _getId(json['company_id'])
      ..companyNameFromId = _getName(json['company_id'])
      ..commercialPartnerId = _getId(json['commercial_partner_id'])
      ..commercialPartnerName = _getName(json['commercial_partner_id'])
      ..jobPosition = _asString(json['function'])
      ..isCompany = json['is_company'] == true
      ..customerRank = _asInt(json['customer_rank'])
      ..supplierRank = _asInt(json['supplier_rank'])
      ..active = json['active'] == true
      ..activityDateDeadline = _asString(json['activity_date_deadline'])
      ..activityIds = _getIdList(json['activity_ids'])
      ..activityTypeId = _getId(json['activity_type_id'])
      ..activityTypeName = _getName(json['activity_type_id'])
      ..activityUserId = _getId(json['activity_user_id'])
      ..activityUserName = _getName(json['activity_user_id'])
      ..activityState = _asString(json['activity_state'])
      ..activitySummary = _asString(json['activity_summary'])
      ..activityTypeIcon = _asString(json['activity_type_icon'])
      ..parentId = _getId(json['parent_id'])
      ..parentName = _getName(json['parent_id'])
      ..userId = _getId(json['user_id'])
      ..userName = _getName(json['user_id'])
      ..type = _asString(json['type'])
      ..ref = _asString(json['ref'])
      ..companyRegistry = _asString(json['company_registry'])
      ..industryId = _getId(json['industry_id'])
      ..industryName = _getName(json['industry_id'])
      ..partnerLatitude = _asDouble(json['partner_latitude'])
      ..partnerLongitude = _asDouble(json['partner_longitude'])
      ..comment = _asString(json['comment'])
      ..searchServerId = _asInt(json['id']);
  }

  /// Safely converts a dynamic value to a non-empty [String].
  ///
  /// Returns null if:
  /// - Value is not a string
  /// - String is empty
  static String? _asString(dynamic val) {
    if (val is String && val.isNotEmpty) return val;
    return null;
  }

  /// Safely converts a dynamic value to [int].
  ///
  /// Returns null if the value is not an integer.
  static int? _asInt(dynamic val) {
    if (val is int) return val;
    return null;
  }

  /// Safely converts a dynamic value to [double].
  ///
  /// Supports:
  /// - Double values
  /// - Integer values (converted to double)
  ///
  /// Returns null if conversion fails.
  static double? _asDouble(dynamic val) {
    if (val is double) return val;
    if (val is int) return val.toDouble();
    return null;
  }

  /// Extracts a list of integer IDs from a dynamic value.
  ///
  /// Used for many2many relational fields.
  ///
  /// Returns an empty list if the value is not a valid list.
  static List<int> _getIdList(dynamic val) {
    if (val is List) return val.whereType<int>().toList();
    return [];
  }

  /// Extracts the ID from a many2one relational field.
  ///
  /// Expected format:
  /// `[id, name]`
  ///
  /// Returns null if structure is invalid.
  static int? _getId(dynamic val) {
    if (val is List && val.isNotEmpty && val[0] is int) {
      return val[0];
    }
    return null;
  }

  /// Extracts the display name from a many2one relational field.
  ///
  /// Expected format:
  /// `[id, name]`
  ///
  /// Returns null if structure is invalid.
  static String? _getName(dynamic val) {
    if (val is List && val.length > 1 && val[1] is String) {
      return val[1];
    }
    return null;
  }
}
