import 'package:isar_community/isar.dart';

part 'lead_model_isar_graph.g.dart';

/// Isar collection model used for storing CRM Lead graph/analytics data locally.
///
/// This model is primarily used for:
/// - Pipeline stage analytics
/// - Revenue aggregation
/// - Graph/chart visualization
/// - Offline reporting support
///
/// Each record represents summarized lead data grouped by stage.
///
/// ### Notes:
/// - `id` is the local Isar auto-increment primary key.
/// - `stageName` is extracted from Odoo many2one field `stage_id`.
/// - All numeric values default to `0` to prevent null-related UI crashes.
/// - Designed specifically for dashboard and reporting features.
@collection
class LeadModelIsarGraph {
  /// Local Isar auto-increment primary key.
  Id id = Isar.autoIncrement;

  /// Name of the pipeline stage the figures belong to, taken from `stage_id`.
  String? stageName;

  /// Number of leads in the stage. Not read by [LeadModelIsarGraph.fromJson]; callers set it.
  int count = 0;

  /// Total expected revenue (`expected_revenue`) of the stage.
  double expectedRevenue = 0;
  /// Total expected monthly recurring revenue (`recurring_revenue_monthly`).
  double recurringRevenueMonthly = 0;
  /// Total expected recurring revenue (`recurring_revenue`).
  double recurringRevenue = 0;
  /// Probability aggregate (`probability`) of the stage.
  double probability = 0;
  /// Days-to-close aggregate (`day_close`) of the stage.
  double dayClose = 0;
  /// Prorated monthly recurring revenue (`recurring_revenue_monthly_prorated`).
  double recurringRevenueMonthlyProrated = 0;
  /// Prorated recurring revenue (`recurring_revenue_prorated`).
  double recurringRevenueProrated = 0;
  /// Prorated revenue (`prorated_revenue`).
  double proratedRevenue = 0;

  LeadModelIsarGraph();

  /// Creates a [LeadModelIsarGraph] instance from JSON
  /// received from Odoo aggregated RPC response.
  ///
  /// Handles:
  /// - Safe numeric conversion
  /// - Many2one stage field extraction
  /// - Null fallback to `0` for numeric safety
  factory LeadModelIsarGraph.fromJson(Map<String, dynamic> json) {
    return LeadModelIsarGraph()
      ..stageName = _getIdName(json['stage_id'])
      ..expectedRevenue = _asDouble(json['expected_revenue']) ?? 0
      ..recurringRevenueMonthly =
          _asDouble(json['recurring_revenue_monthly']) ?? 0
      ..recurringRevenue = _asDouble(json['recurring_revenue']) ?? 0
      ..probability = _asDouble(json['probability']) ?? 0
      ..dayClose = _asDouble(json['day_close']) ?? 0
      ..recurringRevenueMonthlyProrated =
          _asDouble(json['recurring_revenue_monthly_prorated']) ?? 0
      ..recurringRevenueProrated =
          _asDouble(json['recurring_revenue_prorated']) ?? 0
      ..proratedRevenue = _asDouble(json['prorated_revenue']) ?? 0;
  }

  /// Returns [val] as a `double` when it is numeric, otherwise `null`.
  static double? _asDouble(dynamic val) {
    if (val is num) return val.toDouble();
    return null;
  }

  /// Extracts stage name from Odoo many2one format: `[id, name]`.
  ///
  /// Example:
  /// ```json
  /// "stage_id": [4, "Qualified"]
  /// ```
  static String? _getIdName(dynamic val) {
    if (val is List && val.length > 1 && val[1] is String) {
      return val[1];
    }
    return null;
  }
}
