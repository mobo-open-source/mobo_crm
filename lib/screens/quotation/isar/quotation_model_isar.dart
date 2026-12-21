import 'package:intl/intl.dart';
import 'package:isar_community/isar.dart';

part 'quotation_model_isar.g.dart';

/// Represents a quotation stored in the Isar database.
///
/// Contains all key details of a quotation, including amounts, partner info,
/// activity info, and currency.
@collection
class QuotationModelIsar {
  /// Local Isar auto-increment primary key.
  Id id = Isar.autoIncrement;
  /// Odoo `sale.order` record id.
  int? serverId;
  /// Order reference (`name`), for example `S00012`.
  String? name;
  /// Order state (`draft`, `sent`, `sale`, `done`, `cancel`).
  String? state;

  /// Customer id taken from `partner_id`.
  int? partnerId;
  /// Customer display name taken from `partner_id`.
  String? partnerName;

  /// Order total including tax (`amount_total`).
  double? amountTotal;
  /// Tax amount (`amount_tax`).
  double? amountTax;
  /// Untaxed amount (`amount_untaxed`).
  double? amountUntaxed;
  /// Currency rate applied to the order (`currency_rate`).
  double? currencyRate;
  /// Prepayment percentage (`prepayment_percent`).
  double? prepaymentPercent;

  /// Order date (`date_order`) normalised to `yyyy-MM-dd`.
  String? dateOrder;
  /// Invoicing status (`invoice_status`), such as `to invoice` or `invoiced`.
  String? invoiceStatus;

  /// Salesperson id taken from `user_id`.
  int? userId;
  /// Salesperson display name taken from `user_id`.
  String? userName;

  /// Id of the next activity's type (`activity_type_id`).
  int? activityTypeId;
  /// Display name of the next activity's type.
  String? activityTypeName;

  /// Deadline state of the next activity (`activity_state`), for example
  /// `overdue` or `today`.
  String? activityState;
  /// Id of the user assigned to the next activity (`activity_user_id`).
  int? activityUserId;
  /// Display name of the user assigned to the next activity.
  String? activityUserName;
  /// Summary text of the next activity (`activity_summary`).
  String? activitySummary;
  /// Deadline of the next activity (`activity_date_deadline`) as `yyyy-MM-dd`.
  String? activityDateDeadline;

  /// Currency id taken from `currency_id`.
  int? currencyId;
  /// Currency display name taken from `currency_id`.
  String? currencyname;

  QuotationModelIsar();

  /// Creates an instance from a JSON map (from API or local server).
  factory QuotationModelIsar.fromJson(Map<String, dynamic> json) {
    return QuotationModelIsar()
      ..serverId = _asInt(json['id'])
      ..name = _asString(json['name'])
      ..state = _asString(json['state'])
      ..partnerId = _getId(json['partner_id'])
      ..partnerName = _getName(json['partner_id'])
      ..amountTotal = _asDouble(json['amount_total'])
      ..amountTax = _asDouble(json['amount_tax'])
      ..amountUntaxed = _asDouble(json['amount_untaxed'])
      ..currencyRate = _asDouble(json['currency_rate'])
      ..prepaymentPercent = _asDouble(json['prepayment_percent'])
      ..dateOrder = _parseDate(json['date_order'])
      ..invoiceStatus = _asString(json['invoice_status'])
      ..userId = _getId(json['user_id'])
      ..userName = _getName(json['user_id'])
      ..activityTypeId = _getId(json['activity_type_id'])
      ..activityTypeName = _getName(json['activity_type_id'])
      ..activityState = _asString(json['activity_state'])
      ..activityUserId = _getId(json['activity_user_id'])
      ..activityUserName = _getName(json['activity_user_id'])
      ..activitySummary = _asString(json['activity_summary'])
      ..activityDateDeadline = _parseDate(json['activity_date_deadline'])
      ..currencyId = _getId(json['currency_id'])
      ..currencyname = _getName(json['currency_id']);
  }

  /// Safely converts a dynamic value to int.
  static int? _asInt(dynamic val) => val is int ? val : null;

  /// Safely converts a dynamic value to non-empty String.
  static String? _asString(dynamic val) =>
      (val is String && val.isNotEmpty) ? val : null;

  /// Safely converts a dynamic value to double.
  static double? _asDouble(dynamic val) => val is num ? val.toDouble() : null;

  /// Parses a date string and formats it as 'yyyy-MM-dd'.
  static String? _parseDate(dynamic val) {
    if (val is String && val.isNotEmpty) {
      final parsed = DateTime.tryParse(val);
      if (parsed != null) {
        return DateFormat('yyyy-MM-dd').format(parsed);
      }
    }
    return null;
  }

  /// Extracts the ID from an Odoo-style [id, name] list.
  static int? _getId(dynamic val) =>
      val is List && val.isNotEmpty && val[0] is int ? val[0] : null;

  /// Extracts the name from an Odoo-style [id, name] list.
  static String? _getName(dynamic val) =>
      val is List && val.length > 1 && val[1] is String ? val[1] : null;
}

/// Represents a currency symbol stored in Isar.
@collection
class CurrencySymbolIsar {
  /// Local Isar auto-increment primary key.
  Id id = Isar.autoIncrement;

  /// Odoo `res.currency` record id.
  int? currencyId;
  /// Currency symbol, for example `$`.
  String? symbol;
  /// Currency name, for example `USD`.
  String? name;

  CurrencySymbolIsar();

  /// Creates an instance from JSON map.
  factory CurrencySymbolIsar.fromJson(Map<String, dynamic> json) {
    return CurrencySymbolIsar()
      ..currencyId = json['id'] as int?
      ..symbol = json['symbol'] as String?
      ..name = json['name'] as String?;
  }

  /// Converts the object to a Map (for serialization or storage).
  Map<String, dynamic> toMap() => {
        'id': currencyId,
        'symbol': symbol,
        'name': name,
      };
}
