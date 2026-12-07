import 'package:isar_community/isar.dart';

part 'opportunity_model_isar_graph.g.dart';

/// One cached per-stage summary row of the opportunity graph and pivot views, stored in Isar.
///
/// `OpportunityDataProvider` sums the loaded `crm.lead` records per `crm.stage`
/// and saves one row per stage, so the graph can be drawn offline. The measure
/// fields hold totals over the stage's opportunities (including [probability]
/// and [dayClose], which are sums, not averages).
@collection
class OpportunityModelIsarGraph {
  /// Local Isar primary key, auto-incremented.
  Id id = Isar.autoIncrement;
  /// Name of the `crm.stage` this row summarises.
  String? stageName;

  /// Number of opportunities in the stage.
  int count = 0;

  /// Sum of `expected_revenue` over the stage's opportunities.
  double expectedRevenue = 0;
  /// Sum of `recurring_revenue_monthly` over the stage's opportunities.
  double recurringRevenueMonthly = 0;
  /// Sum of `recurring_revenue` over the stage's opportunities.
  double recurringRevenue = 0;
  /// Sum of `probability` over the stage's opportunities.
  double probability = 0;
  /// Sum of `day_close` (days to close) over the stage's opportunities.
  double dayClose = 0;
  /// Sum of `recurring_revenue_monthly_prorated` over the stage's opportunities.
  double recurringRevenueMonthlyProrated = 0;
  /// Sum of `recurring_revenue_prorated` over the stage's opportunities.
  double recurringRevenueProrated = 0;
  /// Sum of `prorated_revenue` over the stage's opportunities.
  double proratedRevenue = 0;

  OpportunityModelIsarGraph();

  /// Creates an [OpportunityModelIsarGraph] instance from a JSON map.
  ///
  /// Safely converts numeric fields to double and extracts the stage name
  /// from the `[id, name]` list structure used in server responses.
  factory OpportunityModelIsarGraph.fromJson(Map<String, dynamic> json) {
    return OpportunityModelIsarGraph()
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

  /// Safely converts a dynamic value to [double].
  static double? _asDouble(dynamic val) {
    if (val is num) return val.toDouble();
    return null;
  }

  /// Extracts the name from a `[id, name]` list used in server responses.
  ///
  /// Returns null if the input is not a valid list with a string name at index 1.
  static String? _getIdName(dynamic val) {
    if (val is List && val.length > 1 && val[1] is String) {
      return val[1];
    }
    return null;
  }
}
