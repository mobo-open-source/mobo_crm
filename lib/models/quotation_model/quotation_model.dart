/// Represents a sales quotation summary.
///
/// Contains financial totals and partner information.
class QuotationModel {
  /// Database id of the `sale.order` record; 0 when missing.
  final int id;
  /// Name of the customer (`partner_id`), or `Unknown` when unset.
  final String partnerName;
  /// Currency rate of the order (`currency_rate`); 1.0 when missing.
  final double currencyRate;
  /// Required down-payment percentage (`prepayment_percent`); 0 when missing.
  final double prepaymentPercent;
  /// Total tax amount (`amount_tax`); 0 when missing.
  final double amountTax;
  /// Total including tax (`amount_total`); 0 when missing.
  final double amountTotal;
  /// Total excluding tax (`amount_untaxed`); 0 when missing.
  final double amountUntaxed;

  /// Creates a [QuotationModel] instance.
  QuotationModel({
    required this.id,
    required this.partnerName,
    required this.currencyRate,
    required this.prepaymentPercent,
    required this.amountTax,
    required this.amountTotal,
    required this.amountUntaxed,
  });

  /// Creates a [QuotationModel] from a JSON map.
  ///
  /// Provides safe fallbacks for missing or null values.
  factory QuotationModel.fromJson(Map<String, dynamic> json) {
    return QuotationModel(
      id: json['id'] ?? 0,
      partnerName: json['partner_id'] != null && json['partner_id'] is List
          ? json['partner_id'][1]
          : 'Unknown',
      currencyRate: (json['currency_rate'] ?? 1.0).toDouble(),
      prepaymentPercent: (json['prepayment_percent'] ?? 0).toDouble(),
      amountTax: (json['amount_tax'] ?? 0).toDouble(),
      amountTotal: (json['amount_total'] ?? 0).toDouble(),
      amountUntaxed: (json['amount_untaxed'] ?? 0).toDouble(),
    );
  }
}

/// Represents detailed sale order information.
///
/// Includes metadata, financial totals, order lines,
/// optional products, and document attachments.
class SaleOrderData {
  /// Database id of the `sale.order` record.
  final int saleOrderId;
  /// Order reference (`name`), for example `S00012`.
  final String quotationName;
  /// Order state (`state`): `draft`, `sent`, `sale` or `cancel`.
  final String status;
  /// Name of the customer (`partner_id`).
  final String customerName;
  /// Name of the company the order belongs to (`company_id`).
  final String companyName;
  /// Name of the salesperson (`user_id`).
  final String salesperson;
  /// Name of the marketing campaign (`campaign_id`), or `null` if unset.
  final String? campaign;
  /// Name of the UTM medium (`medium_id`), or `null` if unset.
  final String? medium;
  /// Name of the UTM source (`source_id`), or `null` if unset.
  final String? source;
  /// Quotation expiry date (`validity_date`) as text, or `null` if unset.
  final String? validityDate;
  /// Order date (`date_order`) as text, or `null` if unset.
  final String? orderDate;
  /// Whether the customer must sign online to confirm (`require_signature`).
  final bool requireSignature;
  /// Whether the customer must pay online to confirm (`require_payment`).
  final bool requirePayment;
  /// Symbol of the order's currency, or `null` if unknown.
  final String? currencySymbol;
  /// Total including tax (`amount_total`).
  final double totalAmount;
  /// Total excluding tax (`amount_untaxed`).
  final double totaluntaxed;
  /// Total tax amount (`amount_tax`).
  final double taxedAmount;
  /// Order lines, including section and note lines.
  final List<ProductLine> orderLines;
  /// Optional products offered on the quotation (`sale.order.option` rows as maps).
  final List<Map<String, dynamic>> optionalProducts;
  /// Base64-encoded customer signature (`signature`), or `null` if the order is unsigned.
  final String? base64;

  /// Creates a [SaleOrderData] instance.
  SaleOrderData({
    required this.base64,
    required this.taxedAmount,
    required this.totaluntaxed,
    required this.saleOrderId,
    required this.quotationName,
    required this.status,
    required this.customerName,
    required this.companyName,
    required this.salesperson,
    this.campaign,
    this.medium,
    this.source,
    this.validityDate,
    this.orderDate,
    required this.requireSignature,
    required this.requirePayment,
    required this.currencySymbol,
    required this.totalAmount,
    required this.orderLines,
    required this.optionalProducts,
  });
}

/// Represents a single product line inside a sale order.
class ProductLine {
  /// Database id of the `sale.order.line` record, or `null` for a line not yet saved.
  final int? id;
  /// Discount percentage (`discount`), or `null` when not applicable.
  final double? discount;
  /// Product name, or the section/note text for non-product lines.
  final String? product;
  /// Ordered quantity (`product_uom_qty`).
  final double? quantity;
  /// Unit price (`price_unit`).
  final double? unitPrice;
  /// Line subtotal (`price_subtotal`).
  final double? amount;
  /// Line description (`name`).
  final String? description;
  /// Ids of the taxes applied to the line (`tax_id`).
  final List<dynamic> taxIds;
  /// Line `display_type`: `line_section`, `line_note`, or `null` for a regular product line.
  final String? type;
  /// Ids of the product documents (`product_document_ids`) attached to the line.
  final List<int> productDocumentIds;
  /// Id of the existing `sale.order.line` this line was loaded from, or `null` for a line created locally.
  int? orderlineId;
  /// Whether the line is a down-payment line (`is_downpayment`), which cannot be edited like normal lines.
  bool isDownPayment;

  /// Creates a [ProductLine] instance.
  ProductLine({
    required this.description,
    this.type,
    this.discount = 0,
    required this.id,
    required this.product,
    required this.quantity,
    required this.unitPrice,
    required this.amount,
    required this.taxIds,
    this.orderlineId,
    this.isDownPayment = false,
    this.productDocumentIds = const [],
  });

  /// Returns a copy of this [ProductLine] with updated values.
  ProductLine copyWith({
    int? id,
    String? product,
    double? quantity,
    double? unitPrice,
    double? amount,
    String? description,
    List<dynamic>? taxIds,
    String? type,
    bool? isDownPayment,
    int? orderlineId,
    List<int>? productDocumentIds,
  }) {
    return ProductLine(
      id: id ?? this.id,
      isDownPayment: isDownPayment ?? this.isDownPayment,
      orderlineId: orderlineId ?? this.orderlineId,
      product: product ?? this.product,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
      amount: amount ?? this.amount,
      description: description ?? this.description,
      taxIds: taxIds ?? this.taxIds,
      type: type ?? this.type,
      productDocumentIds: productDocumentIds ?? this.productDocumentIds,
    );
  }

  /// Creates a [ProductLine] from a map.
  ///
  /// Supports both `tax_ids` and `tax_id` keys.
  factory ProductLine.fromMap(Map<String, dynamic> map) {
    List<dynamic> taxList = [];
    if (map.containsKey('tax_ids')) {
      taxList = map['tax_ids'] ?? [];
    } else if (map.containsKey('tax_id')) {
      taxList = map['tax_id'] ?? [];
    }

    return ProductLine(
      description: map['description'] as String?,
      id: map['id'] as int?,
      product: map['product'] as String?,
      quantity: (map['quantity'] as num?)?.toDouble(),
      unitPrice: (map['unit_price'] as num?)?.toDouble(),
      amount: (map['amount'] as num?)?.toDouble(),
      discount: (map['discount'] as num?)?.toDouble(),
      taxIds: taxList.map((id) => id as int).toList(),
      type: map['type'] as String?,
      productDocumentIds: (map['product_document_ids'] as List<dynamic>?)
              ?.map((id) => id as int)
              .toList() ??
          [],
    );
  }
}

/// Represents a sale order template configuration.
class SaleOrderTemplate {
  /// Database id of the `sale.order.template` record.
  final int id;
  /// Name of the template (`name`); empty string when missing.
  final String name;
  /// Many2one `mail_template_id` as `[id, name]`, or an empty list when the template has no mail template.
  final List<dynamic>? mailTemplateId;
  /// Number of days the quotation stays valid (`number_of_days`), or `null` if unset.
  final int? numberOfDays;

  /// Creates a [SaleOrderTemplate] instance.
  SaleOrderTemplate({
    required this.id,
    required this.name,
    this.mailTemplateId,
    this.numberOfDays,
  });

  /// Creates a [SaleOrderTemplate] from JSON.
  factory SaleOrderTemplate.fromJson(Map<String, dynamic> json) {
    return SaleOrderTemplate(
      id: json['id'],
      name: json['name'] ?? '',
      mailTemplateId:
          json['mail_template_id'] != false ? json['mail_template_id'] : [],
      numberOfDays: json['number_of_days'],
    );
  }
}

/// Represents a payment term configuration.
class PaymentTerm {
  /// Database id of the `account.payment.term` record.
  final int id;
  /// Name of the payment term (`name`); empty string when missing.
  final String name;

  /// Creates a [PaymentTerm] instance.
  PaymentTerm({
    required this.id,
    required this.name,
  });

  /// Creates a [PaymentTerm] from JSON.
  factory PaymentTerm.fromJson(Map<String, dynamic> json) {
    return PaymentTerm(
      id: json['id'] as int,
      name: json['name'] as String? ?? '',
    );
  }
}
