import 'package:isar_community/isar.dart';

part 'mail_activity_model_isar.g.dart';

/// Represents a summary group of mail activities.
///
/// Stored in Isar local database as a collection. Each group corresponds
/// to a category of activities (e.g., "Leads", "Opportunities") and
/// holds counters for total, planned, overdue, and today’s activities.
@collection
class MailActivityGroupIsar {
   /// Local Isar primary key, auto-incremented.
   Id id = Isar.autoIncrement;
  /// Server-side id of the group (`id` of the systray entry, or a stable hash of the model name when the server gave none).
  int? serverId;
  /// Display name of the group, such as "Lead/Opportunity".
  String? name;
  /// Technical model name the group's activities belong to, for example `crm.lead`.
  String? model;
  /// Relative path of the owning app's icon on the Odoo server; empty when unknown.
  String? icon;
  /// Number of activities due now (overdue plus today), as in Odoo's systray `total_count`.
  int? totalCount;
  /// Number of activities due today.
  int? todayCount;
  /// Number of activities whose deadline has passed.
  int? overdueCount;
  /// Number of activities scheduled after today.
  int? plannedCount;

   /// Constructor for initializing a [MailActivityGroupIsar] object.
   MailActivityGroupIsar({
    this.serverId,
    this.name,
    this.model,
    this.icon,
    this.totalCount,
    this.todayCount,
    this.overdueCount,
    this.plannedCount,
  });

   /// Creates a [MailActivityGroupIsar] instance from JSON data.
   ///
   /// Expects server keys: `id`, `name`, `model`, `icon`, `total_count`, `today_count`,
   /// `overdue_count`, `planned_count`.
  factory MailActivityGroupIsar.fromJson(Map<String, dynamic> json) {
    return MailActivityGroupIsar(
      serverId: json['id'],
      name: json['name'],
      model: json['model'],
      icon: json['icon'],
      totalCount: json['total_count'],
      todayCount: json['today_count'],
      overdueCount: json['overdue_count'],
      plannedCount: json['planned_count'],
    );
  }

   /// Converts the [MailActivityGroupIsar] instance to JSON format.
   Map<String, dynamic> toJson() {
    return {
      'id': serverId,
      'name': name,
      'model': model,
      'icon': icon,
      'total_count': totalCount,
      'today_count': todayCount,
      'overdue_count': overdueCount,
      'planned_count': plannedCount,
    };
  }
}

/// Represents a single mail activity in Isar database.
///
/// Each activity corresponds to a task, meeting, or reminder related to a model record
/// (e.g., a CRM lead). Contains metadata for scheduling, assignment, and categorization.
@collection
class MailActivityIsar {
   /// Local Isar primary key, auto-incremented.
   Id id = Isar.autoIncrement;
  /// Server id of the `mail.activity` record (`id`).
  int? activityId;
  /// Short title of the activity (`summary`); null when empty.
  String? summary;
  /// Note text of the activity (`note`, may contain HTML); null when empty.
  String? note;
  /// Deadline (`date_deadline`) as returned by Odoo (`yyyy-MM-dd`).
  String? dateDeadline;
  /// Id of the `mail.activity.type` (first element of `activity_type_id`), kept as a string.
  String? activityTypeId;
  /// Name of the activity type (second element of `activity_type_id`).
  String? activityTypeName;
  /// Display name of the related record (`res_name`).
  String? resName;
  /// Id of the assigned `res.users` record (first element of `user_id`).
  int? userId;
  /// Name of the assigned user (second element of `user_id`).
  String? userName;
  /// Technical model of the related record (`res_model`).
  String? resModel;
  /// Id of the related record (`res_id`).
  int? resId;
  /// Id of the [MailActivityGroupIsar] this activity was loaded for, used to look up a group's saved activities.
  int? groupId;

   /// Constructor for initializing a [MailActivityIsar] object.
   MailActivityIsar({
    this.activityId,
    this.summary,
    this.note,
    this.dateDeadline,
    this.activityTypeId,
    this.activityTypeName,
    this.resName,
    this.userId,
    this.userName,
    this.resModel,
    this.resId,
    this.groupId,
  });

   /// Creates a [MailActivityIsar] instance from JSON data.
   ///
   /// Handles type checks and converts nested arrays for activity type and user info.
  factory MailActivityIsar.fromJson(Map<String, dynamic> json) {
    return MailActivityIsar(
      activityId: json['id'],
      summary: json['summary'] is String ? json['summary'] : null,
      note: json['note'] is String ? json['note'] : null,
      dateDeadline: json['date_deadline'] is String ? json['date_deadline'] : null,
      activityTypeId: json['activity_type_id'] is List ? json['activity_type_id'][0].toString() : null,
      activityTypeName: json['activity_type_id'] is List ? json['activity_type_id'][1] : null,
      resName: json['res_name'] is String ? json['res_name'] : null,
      userId: json['user_id'] is List ? json['user_id'][0] : null,
      userName: json['user_id'] is List ? json['user_id'][1] : null,
      resModel: json['res_model'] is String ? json['res_model'] : null,
      resId: json['res_id'] is int ? json['res_id'] : null,
      groupId: json['group_id'] is int ? json['group_id'] : null,
    );
  }

   /// Converts the [MailActivityIsar] instance to JSON format.
   ///
   /// Mirrors the shape Odoo itself returns: nested fields like
   /// `activity_type_id` and `user_id` become `[id, name]` lists and anything
   /// that is not set becomes `false` (never a placeholder string, so offline
   /// rows cannot show text such as "N/A" as if it were real data).
  Map<String, dynamic> toJson() {
    return {
      'id': activityId,
      'summary': summary ?? false,
      'note': note ?? false,
      'date_deadline': dateDeadline ?? false,
      'activity_type_id': activityTypeId != null && activityTypeName != null
          ? [int.tryParse(activityTypeId!) ?? 0, activityTypeName]
          : false,
      'res_name': resName ?? false,
      'user_id':
          userId != null && userName != null ? [userId, userName] : false,
      'res_model': resModel ?? false,
      'res_id': resId ?? false,
      'group_id': groupId,
    };
  }
}
