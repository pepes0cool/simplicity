class ActiveConnection {
  final int userId;
  final String displayName;
  final String? role;
  final String? connectionType;
  final String? profilePictureUrl;
  final int? conversationId;
  final String? lastMessageText;
  final DateTime? lastMessageAt;
  final int unreadCount;
  final bool isLastMessageMine;

  const ActiveConnection({
    required this.userId,
    required this.displayName,
    required this.role,
    required this.connectionType,
    required this.profilePictureUrl,
    required this.conversationId,
    required this.lastMessageText,
    required this.lastMessageAt,
    required this.unreadCount,
    required this.isLastMessageMine,
  });

  factory ActiveConnection.fromMap(Map<String, dynamic> json) {
    final user = _nestedMap(json, [
      'user',
      'connected_user',
      'other_user',
      'partner',
    ]);

    final userId = _intFromAny([
      user?['id'],
      user?['user_id'],
      json['user_id'],
      json['connected_user_id'],
      json['other_user_id'],
      json['id'],
    ]);

    final displayName = _buildName(user) ??
        _buildName(json) ??
        _stringOrNullFromAny([
          user?['name'],
          user?['display_name'],
          json['display_name'],
          json['name'],
        ]) ??
        _stringOrNullFromAny([user?['email'], json['email']]) ??
        'User #$userId';

    final conv = _nestedMap(json, [
      'conversation',
      'last_conversation',
      'chat',
    ]);

    return ActiveConnection(
      userId: userId,
      displayName: displayName,
      role: _stringOrNullFromAny([user?['role'], json['role']]),
      connectionType: _stringOrNullFromAny([
        json['connection_type'],
        json['type'],
      ]),
      profilePictureUrl: _stringOrNullFromAny([
        user?['profile_picture_url'],
        user?['avatar_url'],
        json['profile_picture_url'],
        json['avatar_url'],
      ]),
      conversationId: _intOrNullFromAny([
        conv?['id'],
        conv?['conversation_id'],
        json['conversation_id'],
      ]),
      lastMessageText: _stringOrNullFromAny([
        conv?['last_message'],
        conv?['last_message_text'],
        json['last_message'],
        json['last_message_text'],
      ]),
      lastMessageAt: _dateFromAny([
        conv?['last_message_at'],
        conv?['updated_at'],
        json['last_message_at'],
      ]),
      unreadCount: _intFromAny([
        conv?['unread_count'],
        json['unread_count'],
      ]),
      isLastMessageMine: _boolFromAny([
        conv?['is_last_message_mine'],
        json['is_last_message_mine'],
      ], fallback: false),
    );
  }

  ActiveConnection withConversation(ChatConversation conv) {
    return ActiveConnection(
      userId: userId,
      displayName: displayName,
      role: role,
      connectionType: connectionType,
      profilePictureUrl: profilePictureUrl,
      conversationId: conv.id,
      lastMessageText: conv.lastMessageText,
      lastMessageAt: conv.lastMessageAt,
      unreadCount: conv.unreadCount,
      isLastMessageMine: conv.isLastMessageMine,
    );
  }

  ActiveConnection withUnreadCleared() {
    return ActiveConnection(
      userId: userId,
      displayName: displayName,
      role: role,
      connectionType: connectionType,
      profilePictureUrl: profilePictureUrl,
      conversationId: conversationId,
      lastMessageText: lastMessageText,
      lastMessageAt: lastMessageAt,
      unreadCount: 0,
      isLastMessageMine: isLastMessageMine,
    );
  }
}

class ChatConversation {
  final int id;
  final int otherUserId;
  final String otherUserName;
  final String? otherUserRole;
  final String? otherUserProfilePicture;
  final String? lastMessageText;
  final DateTime? lastMessageAt;
  final int unreadCount;
  final bool isLastMessageMine;

  const ChatConversation({
    required this.id,
    required this.otherUserId,
    required this.otherUserName,
    required this.otherUserRole,
    required this.otherUserProfilePicture,
    required this.lastMessageText,
    required this.lastMessageAt,
    required this.unreadCount,
    required this.isLastMessageMine,
  });

  factory ChatConversation.fromMap(Map<String, dynamic> json) {
    final other = _nestedMap(json, [
      'other_user',
      'partner',
      'user',
      'participant',
    ]);

    final otherId = _intFromAny([
      other?['id'],
      other?['user_id'],
      json['other_user_id'],
      json['connected_user_id'],
      json['partner_id'],
    ]);

    final otherName = _buildName(other) ??
        _buildName(json) ??
        _stringOrNullFromAny([
          other?['name'],
          other?['display_name'],
          json['other_user_name'],
        ]) ??
        _stringOrNullFromAny([other?['email']]) ??
        'User #$otherId';

    final lastMsg = _nestedMap(json, ['last_message']);

    return ChatConversation(
      id: _intFromAny([json['id'], json['conversation_id']]),
      otherUserId: otherId,
      otherUserName: otherName,
      otherUserRole: _stringOrNullFromAny([
        other?['role'],
        json['other_user_role'],
      ]),
      otherUserProfilePicture: _stringOrNullFromAny([
        other?['profile_picture_url'],
        other?['avatar_url'],
        json['other_user_profile_picture'],
        json['profile_picture_url'],
        json['avatar_url'],
      ]),
      lastMessageText: _stringOrNullFromAny([
        lastMsg?['text'],
        lastMsg?['content'],
        json['last_message_text'],
        json['last_message'],
      ]),
      lastMessageAt: _dateFromAny([
        lastMsg?['created_at'],
        json['last_message_at'],
        json['updated_at'],
      ]),
      unreadCount: _intFromAny([json['unread_count']]),
      isLastMessageMine: _boolFromAny(
        [json['is_last_message_mine']],
        fallback: false,
      ),
    );
  }
}

class ChatMessage {
  final int id;
  final int conversationId;
  final int senderId;
  final String text;
  final DateTime? createdAt;
  final bool isRead;

  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.text,
    required this.createdAt,
    required this.isRead,
  });

  factory ChatMessage.fromMap(Map<String, dynamic> json) {
    return ChatMessage(
      id: _intFromAny([json['id'], json['message_id']]),
      conversationId: _intFromAny([
        json['conversation_id'],
        json['conversationId'],
      ]),
      senderId: _intFromAny([
        json['sender_user_id'],
        json['sender_id'],
        json['from_user_id'],
        json['user_id'],
      ]),
      text: _stringFromAny([
        json['text'],
        json['content'],
        json['body'],
        json['message'],
      ]),
      createdAt: _dateFromAny([json['created_at'], json['sent_at']]),
      isRead: _boolFromAny([json['is_read'], json['read']], fallback: false),
    );
  }
}

// ---------------------------------------------------------------------------
// Private helpers (mirror the pattern from community.dart)
// ---------------------------------------------------------------------------

Map<String, dynamic>? _nestedMap(
  Map<String, dynamic> root,
  List<String> keys,
) {
  for (final key in keys) {
    final value = root[key];
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return value.map((k, v) => MapEntry(k.toString(), v));
  }
  return null;
}

String? _buildName(Map<String, dynamic>? json) {
  if (json == null) return null;
  final first = _stringOrNullFromAny([json['first_name'], json['firstName']]);
  final last = _stringOrNullFromAny([json['last_name'], json['lastName']]);
  final full = [first, last].whereType<String>().join(' ').trim();
  return full.isEmpty ? null : full;
}

bool _boolFromAny(List<dynamic> values, {required bool fallback}) {
  for (final v in values) {
    if (v is bool) return v;
    if (v is num) return v != 0;
    if (v == null) continue;
    final t = v.toString().trim().toLowerCase();
    if (t == 'true' || t == '1') return true;
    if (t == 'false' || t == '0') return false;
  }
  return fallback;
}

int _intFromAny(List<dynamic> values) {
  for (final v in values) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v == null) continue;
    final p = int.tryParse(v.toString());
    if (p != null) return p;
  }
  return 0;
}

int? _intOrNullFromAny(List<dynamic> values) {
  for (final v in values) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v == null) continue;
    final p = int.tryParse(v.toString());
    if (p != null) return p;
  }
  return null;
}

String _stringFromAny(List<dynamic> values) =>
    _stringOrNullFromAny(values) ?? '';

String? _stringOrNullFromAny(List<dynamic> values) {
  for (final v in values) {
    if (v is Map) {
      final map = v.map((k, val) => MapEntry(k.toString(), val));
      final isValid = _boolFromAny([map['valid'], map['Valid']], fallback: true);
      if (!isValid) continue;
      final nested = _stringOrNullFromAny([
        map['String'],
        map['string'],
        map['value'],
        map['text'],
        map['name'],
      ]);
      if (nested != null && nested.isNotEmpty) return nested;
      continue;
    }
    final text = v?.toString().trim();
    if (text != null && text.isNotEmpty) return text;
  }
  return null;
}

DateTime? _dateFromAny(List<dynamic> values) {
  for (final v in values) {
    if (v == null) continue;
    if (v is DateTime) return v;
    final p = DateTime.tryParse(v.toString());
    if (p != null) return p;
  }
  return null;
}
