import 'package:isar_community/isar.dart';

part 'sale_order_models.g.dart';

/// Represents a cached sale order in Isar.
///
/// Stores all relevant details of a sale order, including customer, company,
/// payment, fiscal position, campaign, and other metadata. Can be constructed
/// from a JSON map.
@collection
class SaleOrderIsarCache {
  SaleOrderIsarCache();

  /// Local Isar auto-increment primary key.
  Id id = Isar.autoIncrement;
  /// Odoo `sale.order` record id.
  int? serverId;
  /// Order reference (`name`).
  String? name;
  /// Order state (`draft`, `sent`, `sale`, `done`, `cancel`).
  String? state;
  /// Ids of the linked invoices (`invoice_ids`).
  List<int>? invoiceIds;
  /// Customer signature image (`signature`), typically base64 encoded.
  String? signature;
  /// Name of the person who signed (`signed_by`).
  String? signedBy;
  /// Date and time the order was signed online (`signed_on`).
  String? signedOn;
  /// Promised delivery date (`commitment_date`).
  String? commitmentDate;
  /// Formatted customer address, read from the `customerAddress` key supplied
  /// by the caller (not an Odoo field).
  String? customerAddress;
  /// Salesperson id taken from `user_id`.
  int? userId;
  /// Salesperson display name taken from `user_id`.
  String? userName;

  /// Company id taken from `company_id`.
  int? companyId;
  /// Company display name taken from `company_id`.
  String? companyName;

  /// Whether the customer must sign online to confirm (`require_signature`).
  bool? requireSignature;
  /// Whether the customer must pay online to confirm (`require_payment`).
  bool? requirePayment;
  /// Customer reference (`client_order_ref`).
  String? clientOrderRef;

  /// Fiscal position id taken from `fiscal_position_id`.
  int? fiscalPositionId;
  /// Fiscal position display name.
  String? fiscalPositionName;

  /// Invoicing journal id taken from `journal_id`.
  int? journalId;
  /// Invoicing journal display name.
  String? journalName;

  /// Source document (`origin`).
  String? origin;
  /// Untaxed amount (`amount_untaxed`).
  double? amountUntaxed;

  /// Linked CRM opportunity id (`opportunity_id`).
  int? opportunityId;

  /// Marketing campaign id taken from `campaign_id`.
  int? campaignId;
  /// Marketing campaign display name.
  String? campaignName;

  /// Marketing medium id taken from `medium_id`.
  int? mediumId;
  /// Marketing medium display name.
  String? mediumName;

  /// Marketing source id taken from `source_id`.
  int? sourceId;
  /// Marketing source display name.
  String? sourceName;

  /// Sales team id taken from `team_id`.
  int? teamId;
  /// Invoicing status (`invoice_status`).
  String? invoiceStatus;
  /// Ids of the order's tags (`tag_ids`).
  List<int>? tagIds;

  /// Quotation template id taken from `sale_order_template_id`.
  int? saleOrderTemplateId;
  /// Quotation template display name.
  String? saleOrderTemplateName;

  /// Quotation expiration date (`validity_date`).
  String? validityDate;
  /// Order date (`date_order`).
  String? dateOrder;

  /// Payment terms id taken from `payment_term_id`.
  int? paymentTermId;
  /// Payment terms display name.
  String? paymentTermName;

  /// Customer id taken from `partner_id`.
  int? partnerId;
  /// Customer display name taken from `partner_id`.
  String? partnerName;

  /// Order total including tax (`amount_total`).
  double? amountTotal;
  /// Tax amount (`amount_tax`).
  double? amountTax;

  /// Currency id taken from `currency_id`.
  int? currencyId;
  /// Currency symbol; not populated by `fromJson`, so callers set it separately.
  String? currencySymbol;

  /// Indexed server ID for search queries.
  @Index(type: IndexType.value)
  int? searchServerId;

  /// Factory method to create a `SaleOrderIsarCache` from a JSON map.
  factory SaleOrderIsarCache.fromJson(Map<String, dynamic> json) {
    return SaleOrderIsarCache()
      ..serverId = _asInt(json['id'])
      ..name = _asString(json['name'])
      ..customerAddress = _asString(json['customerAddress'])
      ..state = _asString(json['state'])
      ..invoiceIds = _getIdList(json['invoice_ids'])
      ..signature = _asString(json['signature'])
      ..signedBy = _asString(json['signed_by'])
      ..signedOn = _asString(json['signed_on'])
      ..commitmentDate = _asString(json['commitment_date'])
      ..userId = _getId(json['user_id'])
      ..userName = _getName(json['user_id'])
      ..companyId = _getId(json['company_id'])
      ..companyName = _getName(json['company_id'])
      ..requireSignature = json['require_signature'] == true
      ..requirePayment = json['require_payment'] == true
      ..clientOrderRef = _asString(json['client_order_ref'])
      ..fiscalPositionId = _getId(json['fiscal_position_id'])
      ..fiscalPositionName = _getName(json['fiscal_position_id'])
      ..journalId = _getId(json['journal_id'])
      ..journalName = _getName(json['journal_id'])
      ..origin = _asString(json['origin'])
      ..amountUntaxed = _asDouble(json['amount_untaxed'])
      ..opportunityId = _getId(json['opportunity_id'])
      ..campaignId = _getId(json['campaign_id'])
      ..campaignName = _getName(json['campaign_id'])
      ..mediumId = _getId(json['medium_id'])
      ..mediumName = _getName(json['medium_id'])
      ..sourceId = _getId(json['source_id'])
      ..sourceName = _getName(json['source_id'])
      ..teamId = _getId(json['team_id'])
      ..invoiceStatus = _asString(json['invoice_status'])
      ..tagIds = _getIdList(json['tag_ids'])
      ..saleOrderTemplateId = _getId(json['sale_order_template_id'])
      ..saleOrderTemplateName = _getName(json['sale_order_template_id'])
      ..validityDate = _asString(json['validity_date'])
      ..dateOrder = _asString(json['date_order'])
      ..paymentTermId = _getId(json['payment_term_id'])
      ..paymentTermName = _getName(json['payment_term_id'])
      ..partnerId = _getId(json['partner_id'])
      ..partnerName = _getName(json['partner_id'])
      ..amountTotal = _asDouble(json['amount_total'])
      ..amountTax = _asDouble(json['amount_tax'])
      ..currencyId = _getId(json['currency_id'])
      ..searchServerId = _asInt(json['id']);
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

  /// Returns the integer entries of [val] when it is a list, otherwise an empty list.
  static List<int> _getIdList(dynamic val) {
    if (val is List) return val.whereType<int>().toList();
    return [];
  }

  /// Returns the id from an Odoo `[id, name]` many2one value, or `null` for
  /// `false` or empty values.
  static int? _getId(dynamic val) {
    if (val is List && val.isNotEmpty && val[0] is int) {
      return val[0];
    }
    return null;
  }

  /// Returns the display name from an Odoo `[id, name]` many2one value, or
  /// `null` for `false` or empty values.
  static String? _getName(dynamic val) {
    if (val is List && val.length > 1 && val[1] is String) {
      return val[1];
    }
    return null;
  }
}

/// Represents a cached sale order line in Isar.
///
/// Stores details for individual line items of a sale order, including product,
/// quantity, price, tax, discount, and downpayment status.
@collection
class SaleOrderLineIsarCache {
  SaleOrderLineIsarCache();

  /// Local Isar auto-increment primary key.
  Id id = Isar.autoIncrement;
  /// Odoo `sale.order` id of the order this line belongs to.
  int? saleOrderId;
  /// Odoo `sale.order.line` record id.
  int? orderLineId;
  /// Product id taken from `product_id`.
  int? productId;
  /// Product display name; for down payment or note lines this is the line
  /// `name` instead.
  String? productName;
  /// Line description (`name`).
  String? name;
  /// Ordered quantity (`product_uom_qty`).
  double? productUomQty;
  /// Unit price (`price_unit`).
  double? priceUnit;
  /// Line type (`display_type`): `line_section`, `line_note`, or `null` for a
  /// normal product line.
  String? displayType;
  /// Ids of the taxes applied to the line.
  List<int>? taxIds;
  /// Discount percentage (`discount`).
  double? discount;
  /// Whether the line is a down payment line (`is_downpayment`).
  bool? isDownPayment;
  /// Line subtotal computed locally as quantity times discounted unit price, before tax.
  double? amount;

  /// Indexed sale order ID for search queries.
  @Index(type: IndexType.value)
  int? searchSaleOrderId;

  /// Factory method to create a sale order line from JSON.
  ///
  /// [taxField] specifies which JSON field contains tax IDs.
  factory SaleOrderLineIsarCache.fromOrderLine(
      Map<String, dynamic> json, int saleOrderId, String taxField) {
    final qty = (json['product_uom_qty'] as num?)?.toDouble() ?? 0.0;
    final unitPrice = (json['price_unit'] as num?)?.toDouble() ?? 0.0;
    final discount = (json['discount'] as num?)?.toDouble() ?? 0.0;
    final discountedPrice = unitPrice * (1 - (discount / 100));
    final calculatedAmount = qty * discountedPrice;

    return SaleOrderLineIsarCache()
      ..saleOrderId = saleOrderId
      ..orderLineId = _asInt(json['id'])
      ..productId = _getId(json['product_id'])
      ..productName =
          json['is_downpayment'] == false && json['product_id'] != false
              ? _getName(json['product_id'])
              : _asString(json['name'])
      ..name = json['name'] != false ? _asString(json['name']) : null
      ..productUomQty = qty
      ..priceUnit = unitPrice
      ..displayType =
          json['display_type'] != false ? _asString(json['display_type']) : null
      ..taxIds = _getIdList(json[taxField] ?? [])
      ..discount = discount
      ..isDownPayment = json['is_downpayment'] == true
      ..amount = calculatedAmount
      ..searchSaleOrderId = saleOrderId;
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

  /// Returns the integer entries of [val] when it is a list, otherwise an empty list.
  static List<int> _getIdList(dynamic val) {
    if (val is List) return val.whereType<int>().toList();
    return [];
  }

  /// Returns the id from an Odoo `[id, name]` many2one value, or `null` for
  /// `false` or empty values.
  static int? _getId(dynamic val) {
    if (val is List && val.isNotEmpty && val[0] is int) {
      return val[0];
    }
    return null;
  }

  /// Returns the display name from an Odoo `[id, name]` many2one value, or
  /// `null` for `false` or empty values.
  static String? _getName(dynamic val) {
    if (val is List && val.length > 1 && val[1] is String) {
      return val[1];
    }
    return null;
  }
}

/// Represents a cached sale order option in Isar.
///
/// Stores optional products/services associated with a sale order.
@collection
class SaleOrderOptionIsarCache {
  SaleOrderOptionIsarCache();

  /// Local Isar auto-increment primary key.
  Id id = Isar.autoIncrement;
  /// Odoo `sale.order` id of the order this option belongs to.
  int? saleOrderId;
  /// Odoo `sale.order.option` record id.
  int? optionId;
  /// Product id taken from `product_id`.
  int? productId;
  /// Option display name (copied from the option `name`).
  String? productName;
  /// Option description (`name`).
  String? name;
  /// Unit price (`price_unit`).
  double? priceUnit;
  /// Suggested quantity (`quantity`).
  double? quantity;

  /// Indexed sale order ID for search queries.
  @Index(type: IndexType.value)
  int? searchSaleOrderId;

  /// Factory method to create a sale order option from JSON.
  factory SaleOrderOptionIsarCache.fromOption(
      Map<String, dynamic> json, int saleOrderId) {
    return SaleOrderOptionIsarCache()
      ..saleOrderId = saleOrderId
      ..optionId = _asInt(json['id'])
      ..productId = _getId(json['product_id'])
      ..productName = _asString(json['name'])
      ..name = _asString(json['name'])
      ..priceUnit = _asDouble(json['price_unit'])
      ..quantity = _asDouble(json['quantity'])
      ..searchSaleOrderId = saleOrderId;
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

  /// Returns the id from an Odoo `[id, name]` many2one value, or `null` for
  /// `false` or empty values.
  static int? _getId(dynamic val) {
    if (val is List && val.isNotEmpty && val[0] is int) {
      return val[0];
    }
    return null;
  }
}
