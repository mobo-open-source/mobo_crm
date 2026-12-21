import 'package:isar_community/isar.dart';

part 'chat_model_isar.g.dart';

/// A Discuss channel (`discuss.channel`) cached in Isar for offline use.
///
/// Holds the channel metadata, the display data resolved when it was loaded
/// (partner names, company and user name) and links to its [ChatMessageIsar]
/// messages. [fromJson] maps an Odoo channel record; [toJson] returns the shape
/// the Discuss screens read.
@collection
class ChannelIsar {
  /// Local Isar primary key, auto-incremented.
  Id id = Isar.autoIncrement;
  /// Messages cached for this channel; the inverse side of [ChatMessageIsar.channel].
  final messages = IsarLinks<ChatMessageIsar>();
  /// Server id of the channel (`id`).
  int? serverId;
  /// Channel name (`name`).
  String? name;
  /// Channel type (`channel_type`), such as `chat` for direct messages, `group` or `channel`.
  String? channelType;
  /// Number of members (`member_count`).
  int? memberCount;
  /// Ids of the channel member records (`channel_member_ids`).
  List<int>? channelMemberIds;
  /// Whether the current user is a member (`is_member`).
  bool? isMember;
  /// Display name (`display_name`).
  String? displayName;
  /// Whether the channel has messages (`has_message`).
  bool? hasMessage;
  /// Ids of the channel's website messages (`website_message_ids`).
  List<int>? websiteMessageIds;
  /// Ids of the `res.partner` records that are members (`channel_partner_ids`).
  List<int>? channelPartnerIds;
  /// Channel avatar as a base64 string, taken from `image_128` or else `avatar_128`; may hold an SVG.
  String? imageBase64Svg;
  /// Ids of the partners following the channel (`message_partner_ids`).
  List<int>? messagePartnerIds;
  /// Server token that changes when the avatar does (`avatar_cache_key`).
  String? avatarCacheKey;
  /// Timestamp of the last activity in the channel (`last_interest_dt`), used for ordering.
  String? lastInterestDt;
  /// Number of unread messages (`message_unread_counter`); 0 when the server sent none.
  int? messageUnreadCounter;
  /// Ids of the partners in the channel (`partner_ids`).
  List<int>? partnerIds;
  /// Name of the company the channel was loaded for; supplied by the caller, not by Odoo.
  String? companyName;
  /// Name of the logged-in user when the channel was loaded; supplied by the caller.
  String? currentUserName;
  /// Display names of the partners, resolved by the caller before saving.
  List<String>? partnerNames;

  ChannelIsar({
    this.serverId,
    this.name,
    this.channelType,
    this.memberCount,
    this.channelMemberIds,
    this.isMember,
    this.displayName,
    this.hasMessage,
    this.websiteMessageIds,
    this.channelPartnerIds,
    this.imageBase64Svg,
    this.messagePartnerIds,
    this.avatarCacheKey,
    this.lastInterestDt,
    this.messageUnreadCounter,
    this.partnerIds,
    this.companyName,
    this.currentUserName,
    this.partnerNames,
  });

  /// Creates a [ChannelIsar] instance from Odoo JSON response.
  ///
  /// Handles:
  /// - Safe type checking
  /// - Null fallback values
  /// - Image fallback (`image_128` → `avatar_128`)
  /// - Default unread counter to 0 if null
  ///
  /// Optional Parameters:
  /// - [partnerNames]: Preprocessed partner display names
  /// - [companyName]: Current company name
  /// - [currentUserName]: Logged-in user name
  factory ChannelIsar.fromJson(Map<String, dynamic> json,
      {List<String>? partnerNames,
      String? companyName,
      String? currentUserName}) {
    return ChannelIsar(
      serverId: json['id'] is int ? json['id'] : null,
      name: json['name'] is String ? json['name'] : null,
      channelType: json['channel_type'] is String ? json['channel_type'] : null,
      memberCount: json['member_count'] is int ? json['member_count'] : null,
      channelMemberIds: json['channel_member_ids'] is List
          ? List<int>.from(json['channel_member_ids'])
          : null,
      isMember: json['is_member'] is bool ? json['is_member'] : null,
      displayName: json['display_name'] is String ? json['display_name'] : null,
      hasMessage: json['has_message'] is bool ? json['has_message'] : null,
      websiteMessageIds: json['website_message_ids'] is List
          ? List<int>.from(json['website_message_ids'])
          : null,
      channelPartnerIds: json['channel_partner_ids'] is List
          ? List<int>.from(json['channel_partner_ids'])
          : null,
      imageBase64Svg: json['image_128'] is String
          ? json['image_128']
          : json['avatar_128'] is String
              ? json['avatar_128']
              : null,
      messagePartnerIds: json['message_partner_ids'] is List
          ? List<int>.from(json['message_partner_ids'])
          : null,
      avatarCacheKey:
          json['avatar_cache_key'] is String ? json['avatar_cache_key'] : null,
      lastInterestDt:
          json['last_interest_dt'] is String ? json['last_interest_dt'] : null,
      messageUnreadCounter: json['message_unread_counter'] is int
          ? json['message_unread_counter']
          : 0,
      partnerIds: json['partner_ids'] is List
          ? List<int>.from(json['partner_ids'])
          : null,
      companyName: companyName,
      currentUserName: currentUserName,
      partnerNames: partnerNames,
    );
  }

  /// Converts the channel to the JSON shape the Discuss screens read.
  ///
  /// Null values are replaced by empty or zero defaults, and the avatar is
  /// written to both `image_128` and `avatar_128`.
  Map<String, dynamic> toJson() {
    return {
      'id': serverId,
      'name': name ?? '',
      'channel_type': channelType ?? '',
      'member_count': memberCount ?? 0,
      'channel_member_ids': channelMemberIds ?? [],
      'is_member': isMember ?? false,
      'display_name': displayName ?? '',
      'has_message': hasMessage ?? false,
      'website_message_ids': websiteMessageIds ?? [],
      'channel_partner_ids': channelPartnerIds ?? [],
      'image_128': imageBase64Svg ?? '',
      'avatar_128': imageBase64Svg ?? '',
      'message_partner_ids': messagePartnerIds ?? [],
      'avatar_cache_key': avatarCacheKey ?? '',
      'last_interest_dt': lastInterestDt ?? '',
      'message_unread_counter': messageUnreadCounter ?? 0,
      'partner_ids': partnerIds ?? [],
      'company_name': companyName ?? '',
      'current_user_name': currentUserName ?? '',
      'partner_names': partnerNames ?? [],
    };
  }
}

/// A Discuss message cached in Isar for offline use and incremental fetching.
///
/// Linked to its [ChannelIsar] through [channel] and carries the seen and
/// fetched state derived from the channel's `seen_message_id` and
/// `fetched_message_id`.
@collection
class ChatMessageIsar {
  /// Local Isar primary key, auto-incremented.
  Id id = Isar.autoIncrement;

  /// Server id of the message (`id`).
  int? messageId;
  /// Message body (`body`), HTML as sent by Odoo.
  String? body;
  /// Message timestamp (`date`, or `create_date` when absent) as returned by Odoo.
  String? date;
  /// Server id of the channel the message belongs to (`res_id`).
  int? channelId;
  /// Id of the last message seen by the channel's members at load time.
  int? seenMessageId;
  /// Id of the last message fetched by the channel's members at load time.
  int? fetchedMessageId;
  /// Number of unread messages in the channel when this message was cached.
  int? messageUnreadCounter;
  /// Whether the message id is at or below [seenMessageId].
  bool? isSeen;
  /// Whether the message id is at or below [fetchedMessageId].
  bool? isFetched;

  /// The channel this message belongs to.
  @Backlink(to: 'messages')
  final channel = IsarLink<ChannelIsar>();

  ChatMessageIsar({
    this.messageId,
    this.body,
    this.date,
    this.channelId,
    this.seenMessageId,
    this.fetchedMessageId,
    this.messageUnreadCounter,
    this.isSeen,
    this.isFetched,
  });

  /// Creates a [ChatMessageIsar] instance from Odoo JSON response.
  ///
  /// Features:
  /// - Supports both `date` and `create_date`
  /// - Computes [isSeen] based on [seenMessageId]
  /// - Computes [isFetched] based on [fetchedMessageId]
  /// - Automatically links message to given [ChannelIsar]
  ///
  /// Parameters:
  /// - [channelIsar]: Associated local channel object
  /// - [seenMessageId]: Last seen message ID
  /// - [fetchedMessageId]: Last fetched message ID
  factory ChatMessageIsar.fromJson(
      Map<String, dynamic> json, ChannelIsar channelIsar,
      {int? seenMessageId, int? fetchedMessageId}) {
    return ChatMessageIsar(
      messageId: json['id'] is int ? json['id'] : null,
      body: json['body'] is String ? json['body'] : null,
      date: json['date'] is String
          ? json['date']
          : json['create_date'] is String
              ? json['create_date']
              : null,
      channelId: json['res_id'] is int ? json['res_id'] : null,
      seenMessageId: seenMessageId,
      fetchedMessageId: fetchedMessageId,
      messageUnreadCounter: json['message_unread_counter'] is int
          ? json['message_unread_counter']
          : 0,
      isSeen: seenMessageId != null &&
          json['id'] != null &&
          json['id'] <= seenMessageId,
      isFetched: fetchedMessageId != null &&
          json['id'] != null &&
          json['id'] <= fetchedMessageId,
    )..channel.value = channelIsar;
  }

  /// Creates an empty placeholder message.
  ///
  /// Used for:
  /// - Initializing channel state
  /// - Avoiding null message lists
  /// - Maintaining consistent linking structure
  ///
  /// Marks message as seen and fetched by default.
  factory ChatMessageIsar.empty(ChannelIsar channelIsar,
      {int? seenMessageId, int? fetchedMessageId}) {
    return ChatMessageIsar(
      messageId: null,
      body: '',
      date: '',
      channelId: channelIsar.serverId,
      seenMessageId: seenMessageId,
      fetchedMessageId: fetchedMessageId,
      messageUnreadCounter: 0,
      isSeen: true,
      isFetched: true,
    )..channel.value = channelIsar;
  }

  /// Converts the message to the JSON shape the chat screen reads.
  ///
  /// Null values are replaced by empty or zero defaults, and the seen and
  /// fetched flags default to true.
  Map<String, dynamic> toJson() {
    return {
      'id': messageId ?? 0,
      'body': body ?? '',
      'date': date ?? '',
      'res_id': channelId ?? 0,
      'message_unread_counter': messageUnreadCounter ?? 0,
      'seen_message_id': seenMessageId,
      'fetched_message_id': fetchedMessageId,
      'is_seen': isSeen ?? true,
      'is_fetched': isFetched ?? true,
    };
  }
}
