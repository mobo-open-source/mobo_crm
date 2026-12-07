import 'package:flutter/material.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:intl/intl.dart';

/// Represents an Odoo mail channel (chat, group, or channel).
///
/// Contains channel metadata, members, unread counters,
/// and avatar-related information.
class Channel {
  /// Database id of the `discuss.channel` record.
  final int id;
  /// Display name resolved for the current user: for a `chat` the other participants' names, otherwise the channel name.
  final String name;
  /// Channel kind (`channel_type`): `channel`, `chat` (direct message) or `group`.
  final String channelType;
  /// Number of members in the channel (`member_count`).
  final int memberCount;
  /// Ids of the channel's member records (`channel_member_ids`).
  final List<int> channelMemberIds;
  /// Decoded avatar image, or `null` when the channel has none or it has not been loaded.
  final MemoryImage? image;
  /// Whether the current user is a member of the channel (`is_member`).
  final bool isMember;
  /// Raw `display_name` of the channel, or `Unnamed Channel` when the server sends `false`.
  final String displayName;
  /// Avatar cache key (`avatar_cache_key`) used to detect changed avatars; empty string when unavailable.
  final String cacheKey;
  /// Base64 avatar data (`image_128`), or `null` when the channel has no image.
  final String? imageBase64Svg;
  /// Number of unread messages for the current user (`message_unread_counter`).
  final int messageUnreadCounter;
  /// Ids of the partners taking part in the channel (`partner_ids`); empty when not sent.
  final List<int> partnerIds;

  /// Creates a [Channel] instance.
  Channel({
    required this.id,
    required this.cacheKey,
    required this.name,
    required this.channelType,
    required this.memberCount,
    required this.channelMemberIds,
    this.image,
    required this.isMember,
    required this.displayName,
    required this.messageUnreadCounter,
    required this.imageBase64Svg,
    required this.partnerIds,
  });

  /// Creates a [Channel] from JSON.
  ///
  /// Computes the channel name depending on the channel type:
  /// - `channel` → Uses display name
  /// - `chat` → Removes current user name from display name
  /// - `group` → Uses partner names if display name is missing
  factory Channel.fromJson(
    Map<String, dynamic> json, {
    required String currentUserName,
    required String companyName,
    required List<String> partnerNames,
  }) {
    String? svgBase64;
    if (json['image_128'] != false &&
        json['image_128'] is String &&
        json['image_128'].isNotEmpty) {
      svgBase64 = json['image_128'];
    }

    final String channelType = json['channel_type'];
    final dynamic displayNameRaw = json['display_name'];
    final bool hasDisplayName = displayNameRaw != false;

    String computedName = 'Unnamed Channel';

    if (channelType == 'channel') {
      computedName = hasDisplayName ? displayNameRaw : 'Unnamed Channel';
    } else if (channelType == 'chat') {
      if (hasDisplayName && displayNameRaw is String) {
        final others = displayNameRaw
            .split(',')
            .map((e) => e.trim())
            .where((name) => name != currentUserName)
            .toList();
        computedName = others.join(', ');
      }
    } else if (channelType == 'group') {
      if (!hasDisplayName) {
        computedName = partnerNames.join(', ');
      } else {
        computedName = displayNameRaw;
      }
    }

    return Channel(
      cacheKey: json.containsKey('avatar_cache_key') &&
              json['avatar_cache_key'] != false
          ? json['avatar_cache_key']
          : '',
      id: json['id'],
      name: computedName,
      channelType: channelType,
      memberCount: json['member_count'],
      channelMemberIds: List<int>.from(json['channel_member_ids']),
      imageBase64Svg: svgBase64,
      isMember: json['is_member'],
      displayName: hasDisplayName ? displayNameRaw : 'Unnamed Channel',
      messageUnreadCounter: json['message_unread_counter'],
      partnerIds: json['partner_ids'] is List
          ? List<int>.from(json['partner_ids'])
          : [],
    );
  }
}

/// Represents a message inside a specific channel.
class ChatMessage {
  /// Id of the message (`mail.message`).
  final int id;
  /// Raw HTML body of the message (`body`).
  final String body;
  /// Date of the message as sent by the server (`date`).
  final String date;
  /// Id of the channel the message belongs to (`res_id`).
  final int channelId;
  /// Title shown for the conversation, taken from the channel's display name.
  final String recordTitle;
  /// Avatar of the conversation, taken from the channel, or `null` if none.
  final MemoryImage? recordImage;
  /// Plain-text preview of the message body, or `No Message` when the body is empty.
  final String lastMessage;
  /// Whether the latest message has been seen by the other participants.
  final bool isSeen;
  /// Whether the latest message has been delivered to the other participants.
  final bool isFetched;
  /// Number of unread messages in the channel.
  final int messageUnreadCounter;
  /// Channel this message belongs to.
  final Channel channel;
  /// Time of the message formatted as `h:mm a` in the device's timezone.
  final String lastUpdate;

  /// Creates a [ChatMessage] instance.
  ChatMessage({
    required this.id,
    required this.body,
    required this.date,
    required this.channelId,
    required this.recordTitle,
    required this.channel,
    this.recordImage,
    required this.lastMessage,
    required this.isSeen,
    required this.lastUpdate,
    required this.isFetched,
    required this.messageUnreadCounter,
  });

  /// Creates a copy of the current [ChatMessage]
  /// with optional updated values.
  ChatMessage copyWith({
    int? id,
    String? body,
    String? date,
    int? channelId,
    String? recordTitle,
    MemoryImage? recordImage,
    String? lastMessage,
    bool? isSeen,
    bool? isFetched,
    int? messageUnreadCounter,
    Channel? channel,
    String? lastUpdate,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      body: body ?? this.body,
      date: date ?? this.date,
      channelId: channelId ?? this.channelId,
      recordTitle: recordTitle ?? this.recordTitle,
      recordImage: recordImage ?? this.recordImage,
      lastMessage: lastMessage ?? this.lastMessage,
      isSeen: isSeen ?? this.isSeen,
      isFetched: isFetched ?? this.isFetched,
      messageUnreadCounter: messageUnreadCounter ?? this.messageUnreadCounter,
      channel: channel ?? this.channel,
      lastUpdate: lastUpdate ?? this.lastUpdate,
    );
  }

  /// Creates an empty placeholder message for a channel.
  factory ChatMessage.empty(
    Channel channel, {
    int? seenMessageId,
    int? fetchedMessageId,
  }) {
    return ChatMessage(
      id: -1,
      body: '',
      date: '',
      channelId: channel.id,
      recordTitle: channel.displayName,
      recordImage: channel.image,
      lastMessage: '',
      isSeen: seenMessageId != null,
      isFetched: fetchedMessageId != null,
      messageUnreadCounter: channel.messageUnreadCounter,
      channel: channel,
      lastUpdate: '',
    );
  }

  /// Creates a [ChatMessage] from JSON data.
  ///
  /// Parses:
  /// - HTML body into plain text
  /// - create_date into local DateTime
  /// - Formats time as `h:mm a`
  factory ChatMessage.fromJson(Map<String, dynamic> json, Channel channel,
      {int? seenMessageId, int? fetchedMessageId}) {
    String createDateString =
        json['create_date'] ?? DateTime.now().toIso8601String();
    DateTime createDate;
    try {
      if (!createDateString.contains('Z') && !createDateString.contains('+')) {
        createDateString = '${createDateString}Z';
      }
      createDate = DateTime.parse(createDateString).toLocal();
    } catch (e) {
      createDate = DateTime.now().toLocal();
    }

    final formattedTime = DateFormat('h:mm a').format(createDate);

    final parsedMessage = json['body'] != ''
        ? _parseHtmlString(json['body'] is String ? json['body'] : 'No Body')
        : 'No Message';

    return ChatMessage(
      lastUpdate: formattedTime,
      channel: channel,
      id: json['id'],
      body: json['body'],
      date: json['date'],
      channelId: json['res_id'],
      recordTitle: channel.displayName,
      recordImage: channel.image,
      lastMessage: parsedMessage,
      isSeen: seenMessageId != null && json['id'] <= seenMessageId,
      isFetched: fetchedMessageId != null && json['id'] <= fetchedMessageId,
      messageUnreadCounter: channel.messageUnreadCounter,
    );
  }

  /// Converts HTML content into plain text.
  static String _parseHtmlString(String htmlString) {
    final document = html_parser.parse(htmlString);
    return document.body?.text ?? '';
  }
}

/// Represents chat list preview model used for
/// conversation overview screens.
class ChatModel {
  /// Conversation title shown in the list.
  final String name;
  /// Plain-text preview of the last message.
  final String message;
  /// Time (or date text) shown beside the conversation.
  final String time;
  /// Timestamp text used to sort conversations by recent activity.
  final String date;
  /// Id of the latest message in the conversation (the name is a typo of `last`).
  final int latMessageId;
  /// Base64 avatar data, or `null` when the conversation has no image.
  final String? avatarBase64Svg;
  /// Channel kind: `channel`, `chat` or `group`.
  final String channelType;
  /// Id of the `discuss.channel` record.
  final int channelId;
  /// Partner id of the other participant in a direct chat, or -1 when there is none.
  final int recipientId;
  /// Number of unread messages.
  final int unreadCount;
  /// Whether the other participant is online; not currently populated and always `false`.
  final bool isOnline;
  /// Whether the last message has been seen.
  final bool isSeen;
  /// Whether the last message has been delivered.
  final bool isFetched;
  /// Avatar cache key used to refresh the cached avatar; mutable so it can be updated in place.
  String cacheKey;
  /// Channel id, used as the unique identifier of the conversation.
  final int id;

  /// Creates a [ChatModel] instance.
  ChatModel({
    required this.name,
    required this.message,
    required this.time,
    required this.date,
    this.avatarBase64Svg,
    required this.latMessageId,
    required this.cacheKey,
    required this.channelType,
    required this.channelId,
    required this.recipientId,
    required this.unreadCount,
    required this.isOnline,
    required this.isSeen,
    required this.isFetched,
    required this.id,
  });
}

/// Represents a detailed mail message from Odoo.
class Message {
  /// Id of the message's author partner (`author_id`), or 0 when unknown.
  final int createId;
  /// Name of the user who created the message (`create_uid`), or `Unknown`.
  final String author;
  /// URL of the author's avatar; currently always empty.
  final String avatarUrl;
  /// Creation time (`create_date`) converted to local time.
  final DateTime date;
  /// Creation time formatted as `h:mm a`.
  final String time;
  /// Plain-text body, or the subtype description when the body and tracking values are empty.
  final String content;
  /// Domain part of the sender's email (`email_from`), or `Unknown`.
  final String company;
  /// Odoo `message_type`, such as `comment` or `notification`; empty string when missing.
  final String messageType;
  /// Whether the author's name contains `odoo`, which marks automated messages.
  final bool isBot;
  /// Id of the record the message is posted on (`res_id`), not the id of the message itself.
  final int id;
  /// Name of the message subtype (`subtype_id`), for example `Note`; empty when missing.
  final String subType;
  /// Field changes attached to the message (`tracking_value_ids`); empty when none.
  final List<TrackingValue> trackingValues;

  /// Creates a [Message] instance.
  Message({
    required this.createId,
    required this.author,
    required this.avatarUrl,
    required this.date,
    required this.subType,
    required this.time,
    required this.content,
    required this.company,
    required this.id,
    required this.messageType,
    required this.isBot,
    required this.trackingValues,
  });

  /// Creates a [Message] from JSON.
  ///
  /// - Extracts author information
  /// - Parses HTML body
  /// - Converts timestamps
  /// - Maps tracking values
  ///
  /// [subtypeDescriptions] maps a subtype id to its description, shown for
  /// a message that carries no text of its own — like Odoo's chatter does
  /// for e.g. "Lead/Opportunity created", whose body is empty.
  factory Message.fromJson(
    Map<String, dynamic> json, {
    Map<int, TrackingValue>? trackingMap,
    Map<int, String>? subtypeDescriptions,
  }) {
    final authorData =
        json['create_uid'] is List && json['create_uid'].length >= 2
            ? json['create_uid'][1]
            : 'Unknown';
    final authorId = json['author_id'] is List && json['author_id'].length >= 2
        ? json['author_id'][0]
        : 0;
    final sub = json['subtype_id'] is List && json['subtype_id'].length >= 2
        ? json['subtype_id'][1]
        : null;
    // Odoo sends `false` for empty fields; one such message used to throw
    // here and take the whole chatter down with it.
    final emailFrom = json['email_from'];
    final company = emailFrom is String && emailFrom.contains('@')
        ? emailFrom.split('@').last.split('.')[0]
        : 'Unknown';
    final rawBody = json['body'] is String ? json['body'] as String : '';
    final parsedBody = html_parser.parse(rawBody).body?.text.trim() ?? '';
    final id = json['res_id'];
    String createDateString =
        json['create_date'] ?? DateTime.now().toIso8601String();
    DateTime createDate;
    try {
      if (!createDateString.contains('Z') && !createDateString.contains('+')) {
        createDateString = '${createDateString}Z';
      }
      createDate = DateTime.parse(createDateString).toLocal();
    } catch (e) {
      createDate = DateTime.now().toLocal();
    }

    final formattedTime = DateFormat('h:mm a').format(createDate);

    final trackingIds = List<int>.from(json['tracking_value_ids'] ?? []);
    List<TrackingValue> trackingValues = trackingMap != null
        ? trackingIds
            .map((id) => trackingMap[id])
            .whereType<TrackingValue>()
            .toList()
        : [];

    final subtypeId = json['subtype_id'] is List && json['subtype_id'].isNotEmpty
        ? json['subtype_id'][0]
        : null;
    final content = parsedBody.isEmpty && trackingValues.isEmpty
        ? (subtypeDescriptions?[subtypeId] ?? '')
        : parsedBody;

    return Message(
      id: id,
      createId: authorId,
      author: authorData,
      avatarUrl: '',
      date: createDate,
      time: formattedTime,
      subType: sub is String ? sub : '',
      content: content,
      company: company,
      messageType: json['message_type'] ?? '',
      isBot: authorData.toLowerCase().contains('odoo'),
      trackingValues: trackingValues,
    );
  }
}

/// Represents a field tracking change in Odoo.
///
/// Used for showing old and new values when
/// a record is updated.
class TrackingValue {
  /// Database id of the `mail.tracking.value` record.
  final int id;
  /// Previous value as text (`old_value_char` or `old_value_float`); `None` when empty.
  final String oldValue;
  /// New value as text (`new_value_char` or `new_value_float`); `None` when empty.
  final String newValue;
  /// Label of the tracked field (`field_id`) with the technical suffix in parentheses removed.
  final String fieldId;

  /// Creates a [TrackingValue] instance.
  TrackingValue({
    required this.id,
    required this.oldValue,
    required this.newValue,
    required this.fieldId,
  });

  /// Creates a [TrackingValue] from JSON.
  ///
  /// Extracts:
  /// - Field name (cleaned from metadata)
  /// - Old value (char or float)
  /// - New value (char or float)
  factory TrackingValue.fromJson(Map<String, dynamic> json) {
    String rawField = json['field_id'][1];
    String cleanField =
        rawField.contains('(') ? rawField.split('(')[0].trim() : rawField;
    final oldChar = json['old_value_char'];
    final newChar = json['new_value_char'];
    final oldFloat = json['old_value_float'];
    final newFloat = json['new_value_float'];

    final oldValue = (oldChar != null && oldChar != false)
        ? oldChar
        : (oldFloat != null && oldFloat != false)
            ? oldFloat.toString()
            : 'None';

    final newValue = (newChar != null && newChar != false)
        ? newChar
        : (newFloat != null && newFloat != false)
            ? newFloat.toString()
            : 'None';
    return TrackingValue(
      id: json['id'],
      oldValue: oldValue,
      newValue: newValue,
      fieldId: cleanField,
    );
  }
}
