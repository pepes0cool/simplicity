enum NearbyConnectionStatus {
  none,
  pendingOutgoing,
  pendingIncoming,
  active,
  rejected,
}

enum CommunityReaction { like, dislike }

class CommunityPage<T> {
  final List<T> items;
  final int page;
  final int pageSize;
  final int total;
  final int totalPages;
  final bool hasNext;

  const CommunityPage({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.total,
    required this.totalPages,
    required this.hasNext,
  });

  factory CommunityPage.fromDataMap(
    Map<String, dynamic> data, {
    required List<T> items,
  }) {
    final page = _intFromAny([data['page']]);
    final pageSize = _intFromAny([data['page_size']]);
    final total = _intFromAny([data['total']]);
    final totalPages = _intFromAny([data['total_pages']]);
    final hasNext = _boolFromAny([
      data['has_next'],
      page > 0 && totalPages > 0 ? page < totalPages : null,
    ], fallback: false);

    return CommunityPage<T>(
      items: items,
      page: page <= 0 ? 1 : page,
      pageSize: pageSize <= 0 ? items.length : pageSize,
      total: total < items.length ? items.length : total,
      totalPages: totalPages < 0 ? 0 : totalPages,
      hasNext: hasNext,
    );
  }
}

class ForumItem {
  final int id;
  final String name;
  final String? description;
  final int postCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ForumItem({
    required this.id,
    required this.name,
    required this.description,
    required this.postCount,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isChallengeForum => name.toLowerCase().contains('challenge');

  factory ForumItem.fromMap(Map<String, dynamic> json) {
    return ForumItem(
      id: _intFromAny([json['id'], json['forum_id']]),
      name: _stringFromAny([json['name'], json['forum_name']]),
      description: _stringOrNullFromAny([
        json['description'],
        json['desc'],
        json['about'],
      ]),
      postCount: _intFromAny([
        json['post_count'],
        json['posts_count'],
        json['total_posts'],
      ]),
      createdAt: _dateFromAny([json['created_at']]),
      updatedAt: _dateFromAny([json['updated_at']]),
    );
  }
}

class ForumPostItem {
  final int id;
  final int forumId;
  final int userId;
  final String title;
  final String content;
  final List<String> images;
  final int likeCount;
  final int dislikeCount;
  final CommunityReaction? userReaction;
  final int commentCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? authorName;
  final String? authorProfilePictureUrl;
  final bool isOfficialAccount;
  final String? officialLabel;
  final String? officialBadgeStyle;

  const ForumPostItem({
    required this.id,
    required this.forumId,
    required this.userId,
    required this.title,
    required this.content,
    required this.images,
    required this.likeCount,
    required this.dislikeCount,
    required this.userReaction,
    required this.commentCount,
    required this.createdAt,
    required this.updatedAt,
    required this.authorName,
    this.authorProfilePictureUrl,
    required this.isOfficialAccount,
    required this.officialLabel,
    required this.officialBadgeStyle,
  });

  factory ForumPostItem.fromMap(Map<String, dynamic> json) {
    final rawAuthor = json['author'];
    final authorMap = rawAuthor is Map<String, dynamic> ? rawAuthor : null;
    final rawUser = json['user'];
    final userMap = rawUser is Map<String, dynamic> ? rawUser : null;

    return ForumPostItem(
      id: _intFromAny([json['id'], json['post_id']]),
      forumId: _intFromAny([json['forum_id'], json['forumId']]),
      userId: _intFromAny([
        json['user_id'],
        json['author_id'],
        json['owner_id'],
      ]),
      title: _stringFromAny([json['title']]),
      content: _stringFromAny([json['content'], json['body']]),
      images: _stringList(json['images']),
      likeCount: _intFromAny([json['like_count'], json['likes_count']]),
      dislikeCount: _intFromAny([
        json['dislike_count'],
        json['dislikes_count'],
      ]),
      userReaction: _reactionFromAny([
        json['user_reaction'],
        json['reaction'],
        json['my_reaction'],
      ]),
      commentCount: _intFromAny([
        json['comment_count'],
        json['comments_count'],
      ]),
      createdAt: _dateFromAny([json['created_at']]),
      updatedAt: _dateFromAny([json['updated_at']]),
      authorName: _stringOrNullFromAny([
        json['author_name'],
        json['user_name'],
        authorMap?['name'],
        userMap?['name'],
        _buildName(authorMap),
        _buildName(userMap),
      ]),
      authorProfilePictureUrl: _stringOrNullFromAny([
        json['author_profile_picture_url'],
        json['profile_picture_url'],
        json['avatar_url'],
        json['image_url'],
        authorMap?['profile_picture_url'],
        authorMap?['avatar_url'],
        authorMap?['image_url'],
        userMap?['profile_picture_url'],
        userMap?['avatar_url'],
        userMap?['image_url'],
      ]),
      isOfficialAccount: _boolFromAny([
        json['is_official_account'],
      ], fallback: false),
      officialLabel: _stringOrNullFromAny([json['official_label']]),
      officialBadgeStyle: _stringOrNullFromAny([json['official_badge_style']]),
    );
  }

  ForumPostItem copyWith({
    int? likeCount,
    int? dislikeCount,
    CommunityReaction? userReaction,
    bool clearUserReaction = false,
    int? commentCount,
    String? authorProfilePictureUrl,
  }) {
    return ForumPostItem(
      id: id,
      forumId: forumId,
      userId: userId,
      title: title,
      content: content,
      images: images,
      likeCount: likeCount ?? this.likeCount,
      dislikeCount: dislikeCount ?? this.dislikeCount,
      userReaction: clearUserReaction
          ? null
          : (userReaction ?? this.userReaction),
      commentCount: commentCount ?? this.commentCount,
      createdAt: createdAt,
      updatedAt: updatedAt,
      authorName: authorName,
      authorProfilePictureUrl:
          authorProfilePictureUrl ?? this.authorProfilePictureUrl,
      isOfficialAccount: isOfficialAccount,
      officialLabel: officialLabel,
      officialBadgeStyle: officialBadgeStyle,
    );
  }
}

class ForumCommentItem {
  final int id;
  final int postId;
  final int userId;
  final String content;
  final List<String> images;
  final int likeCount;
  final int dislikeCount;
  final CommunityReaction? userReaction;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? authorName;
  final String? authorProfilePictureUrl;
  final bool isOfficialAccount;
  final String? officialLabel;
  final String? officialBadgeStyle;

  const ForumCommentItem({
    required this.id,
    required this.postId,
    required this.userId,
    required this.content,
    required this.images,
    required this.likeCount,
    required this.dislikeCount,
    required this.userReaction,
    required this.createdAt,
    required this.updatedAt,
    required this.authorName,
    this.authorProfilePictureUrl,
    required this.isOfficialAccount,
    required this.officialLabel,
    required this.officialBadgeStyle,
  });

  factory ForumCommentItem.fromMap(Map<String, dynamic> json) {
    final rawAuthor = json['author'];
    final authorMap = rawAuthor is Map<String, dynamic> ? rawAuthor : null;
    final rawUser = json['user'];
    final userMap = rawUser is Map<String, dynamic> ? rawUser : null;

    return ForumCommentItem(
      id: _intFromAny([json['id'], json['comment_id']]),
      postId: _intFromAny([json['post_id'], json['postId']]),
      userId: _intFromAny([
        json['user_id'],
        json['author_id'],
        json['owner_id'],
      ]),
      content: _stringFromAny([json['content'], json['body']]),
      images: _stringList(json['images']),
      likeCount: _intFromAny([json['like_count'], json['likes_count']]),
      dislikeCount: _intFromAny([
        json['dislike_count'],
        json['dislikes_count'],
      ]),
      userReaction: _reactionFromAny([
        json['user_reaction'],
        json['reaction'],
        json['my_reaction'],
      ]),
      createdAt: _dateFromAny([json['created_at']]),
      updatedAt: _dateFromAny([json['updated_at']]),
      authorName: _stringOrNullFromAny([
        json['author_name'],
        json['user_name'],
        authorMap?['name'],
        userMap?['name'],
        _buildName(authorMap),
        _buildName(userMap),
      ]),
      authorProfilePictureUrl: _stringOrNullFromAny([
        json['author_profile_picture_url'],
        json['profile_picture_url'],
        json['avatar_url'],
        json['image_url'],
        authorMap?['profile_picture_url'],
        authorMap?['avatar_url'],
        authorMap?['image_url'],
        userMap?['profile_picture_url'],
        userMap?['avatar_url'],
        userMap?['image_url'],
      ]),
      isOfficialAccount: _boolFromAny([
        json['is_official_account'],
      ], fallback: false),
      officialLabel: _stringOrNullFromAny([json['official_label']]),
      officialBadgeStyle: _stringOrNullFromAny([json['official_badge_style']]),
    );
  }

  ForumCommentItem copyWith({
    int? likeCount,
    int? dislikeCount,
    CommunityReaction? userReaction,
    bool clearUserReaction = false,
    String? authorProfilePictureUrl,
  }) {
    return ForumCommentItem(
      id: id,
      postId: postId,
      userId: userId,
      content: content,
      images: images,
      likeCount: likeCount ?? this.likeCount,
      dislikeCount: dislikeCount ?? this.dislikeCount,
      userReaction: clearUserReaction
          ? null
          : (userReaction ?? this.userReaction),
      createdAt: createdAt,
      updatedAt: updatedAt,
      authorName: authorName,
      authorProfilePictureUrl:
          authorProfilePictureUrl ?? this.authorProfilePictureUrl,
      isOfficialAccount: isOfficialAccount,
      officialLabel: officialLabel,
      officialBadgeStyle: officialBadgeStyle,
    );
  }
}

class CommunityReactionState {
  final String targetType;
  final int targetId;
  final CommunityReaction? userReaction;
  final int likeCount;
  final int dislikeCount;

  const CommunityReactionState({
    required this.targetType,
    required this.targetId,
    required this.userReaction,
    required this.likeCount,
    required this.dislikeCount,
  });

  factory CommunityReactionState.fromMap(Map<String, dynamic> json) {
    return CommunityReactionState(
      targetType: _stringFromAny([json['target_type']]).toUpperCase(),
      targetId: _intFromAny([json['target_id'], json['id']]),
      userReaction: _reactionFromAny([
        json['user_reaction'],
        json['reaction'],
        json['my_reaction'],
      ]),
      likeCount: _intFromAny([json['like_count']]),
      dislikeCount: _intFromAny([json['dislike_count']]),
    );
  }
}

class NearbyUser {
  final int id;
  final String firstName;
  final String lastName;
  final String email;
  final String role;
  final double? distanceKm;
  final String? profilePictureUrl;
  final double? latitude;
  final double? longitude;
  final NearbyConnectionStatus connectionStatus;
  final String? connectionType;
  final bool? canSendConnectionRequestRaw;
  final DateTime? connectionRequestRetryAfterAt;

  const NearbyUser({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.role,
    required this.distanceKm,
    required this.profilePictureUrl,
    required this.latitude,
    required this.longitude,
    required this.connectionStatus,
    required this.connectionType,
    required this.canSendConnectionRequestRaw,
    required this.connectionRequestRetryAfterAt,
  });

  String get displayName {
    final fullName = '$firstName $lastName'.trim();
    if (fullName.isNotEmpty) return fullName;
    if (email.isNotEmpty) return email;
    return 'User #$id';
  }

  bool get hasPendingOrActiveConnection =>
      connectionStatus == NearbyConnectionStatus.pendingOutgoing ||
      connectionStatus == NearbyConnectionStatus.pendingIncoming ||
      connectionStatus == NearbyConnectionStatus.active;

  bool get isConnectionRequestCooldownActive {
    final retryAt = connectionRequestRetryAfterAt;
    if (retryAt == null) return false;
    return retryAt.isAfter(DateTime.now());
  }

  bool get canSendConnectionRequest {
    if (hasPendingOrActiveConnection) return false;
    if (canSendConnectionRequestRaw != null) {
      if (canSendConnectionRequestRaw!) return true;
      return !isConnectionRequestCooldownActive;
    }
    return !isConnectionRequestCooldownActive;
  }

  NearbyUser copyWith({
    NearbyConnectionStatus? connectionStatus,
    String? connectionType,
    bool? canSendConnectionRequestRaw,
    DateTime? connectionRequestRetryAfterAt,
    bool clearConnectionRequestRetryAfterAt = false,
  }) {
    return NearbyUser(
      id: id,
      firstName: firstName,
      lastName: lastName,
      email: email,
      role: role,
      distanceKm: distanceKm,
      profilePictureUrl: profilePictureUrl,
      latitude: latitude,
      longitude: longitude,
      connectionStatus: connectionStatus ?? this.connectionStatus,
      connectionType: connectionType ?? this.connectionType,
      canSendConnectionRequestRaw:
          canSendConnectionRequestRaw ?? this.canSendConnectionRequestRaw,
      connectionRequestRetryAfterAt: clearConnectionRequestRetryAfterAt
          ? null
          : (connectionRequestRetryAfterAt ??
                this.connectionRequestRetryAfterAt),
    );
  }

  factory NearbyUser.fromMap(Map<String, dynamic> json) {
    final retryAfterAt = _dateFromAny([
      json['connection_request_retry_after_at'],
    ]);
    final retryAfterSeconds = _intOrNullFromAny([
      json['connection_request_retry_after_seconds'],
      json['retry_after_seconds'],
    ]);
    return NearbyUser(
      id: _intFromAny([json['id'], json['user_id']]),
      firstName: _stringFromAny([json['first_name'], json['firstName']]),
      lastName: _stringFromAny([json['last_name'], json['lastName']]),
      email: _stringFromAny([json['email']]),
      role: _stringFromAny([json['role']]),
      distanceKm: _doubleOrNullFromAny([
        json['distance_km'],
        json['distance'],
        json['distanceKm'],
      ]),
      profilePictureUrl: _stringOrNullFromAny([
        json['profile_picture_url'],
        json['avatar_url'],
        json['image_url'],
      ]),
      latitude: _doubleOrNullFromAny([json['latitude'], json['lat']]),
      longitude: _doubleOrNullFromAny([json['longitude'], json['lng']]),
      connectionStatus: _parseNearbyConnectionStatus(
        _stringOrNullFromAny([
          json['connection_status'],
          json['status'],
          json['relationship_status'],
        ]),
      ),
      connectionType: _stringOrNullFromAny([json['connection_type']]),
      canSendConnectionRequestRaw: _boolOrNullFromAny([
        json['can_send_connection_request'],
        json['resend_allowed'],
        json['can_connect'],
      ]),
      connectionRequestRetryAfterAt:
          retryAfterAt ??
          (retryAfterSeconds != null && retryAfterSeconds > 0
              ? DateTime.now().add(Duration(seconds: retryAfterSeconds))
              : null),
    );
  }
}

class PendingConnectionRequest {
  final int userId;
  final String displayName;
  final String? role;
  final String? connectionType;
  final String? notes;
  final DateTime? createdAt;
  final String? profilePictureUrl;

  const PendingConnectionRequest({
    required this.userId,
    required this.displayName,
    required this.role,
    required this.connectionType,
    required this.notes,
    required this.createdAt,
    required this.profilePictureUrl,
  });

  factory PendingConnectionRequest.fromMap(Map<String, dynamic> json) {
    final actor = _nestedMap(json, [
      'from_user',
      'from',
      'requester',
      'source_user',
      'sender',
      'user',
      'request_user',
    ]);
    final actorId = _intFromAny([
      actor?['id'],
      actor?['user_id'],
      json['from_user_id'],
      json['requester_id'],
      json['source_user_id'],
      json['user_id'],
      json['id'],
    ]);
    final actorName = _stringOrNullFromAny([
      actor?['name'],
      actor?['display_name'],
      _buildName(actor),
      _buildName(json),
      json['requester_name'],
      json['from_user_name'],
      json['name'],
    ]);

    return PendingConnectionRequest(
      userId: actorId,
      displayName:
          actorName ??
          _stringOrNullFromAny([actor?['email']]) ??
          'User #$actorId',
      role: _stringOrNullFromAny([actor?['role'], json['role']]),
      connectionType: _stringOrNullFromAny([
        json['connection_type'],
        json['type'],
      ]),
      notes: _stringOrNullFromAny([
        json['notes'],
        json['note'],
        json['message'],
      ]),
      createdAt: _dateFromAny([json['created_at'], json['requested_at']]),
      profilePictureUrl: _stringOrNullFromAny([
        actor?['profile_picture_url'],
        actor?['avatar_url'],
        json['profile_picture_url'],
        json['avatar_url'],
      ]),
    );
  }
}

class ConnectionActionResult {
  final bool success;
  final String? message;
  final Map<String, dynamic>? raw;

  const ConnectionActionResult({
    required this.success,
    required this.message,
    required this.raw,
  });

  factory ConnectionActionResult.fromMap(
    Map<String, dynamic> json, {
    bool defaultSuccess = true,
  }) {
    return ConnectionActionResult(
      success: _boolFromAny([json['success']], fallback: defaultSuccess),
      message: _stringOrNullFromAny([json['message'], json['error']]),
      raw: json,
    );
  }
}

Map<String, dynamic>? _nestedMap(Map<String, dynamic> root, List<String> keys) {
  for (final key in keys) {
    final value = root[key];
    if (value is Map<String, dynamic>) {
      return value;
    }
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), v));
    }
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

List<String> _stringList(dynamic value) {
  if (value is! List) return const [];
  final output = <String>[];
  for (final item in value) {
    if (item is String) {
      final text = item.trim();
      if (text.isNotEmpty) output.add(text);
      continue;
    }
    if (item is Map) {
      final map = item.map((k, v) => MapEntry(k.toString(), v));
      final candidate = _stringOrNullFromAny([
        map['image_url'],
        map['url'],
        map['public_url'],
      ]);
      if (candidate != null && candidate.isNotEmpty) {
        output.add(candidate);
      }
      continue;
    }
    final text = item.toString().trim();
    if (text.isNotEmpty) output.add(text);
  }
  return output.toList(growable: false);
}

bool _boolFromAny(List<dynamic> values, {required bool fallback}) {
  final parsed = _boolOrNullFromAny(values);
  return parsed ?? fallback;
}

bool? _boolOrNullFromAny(List<dynamic> values) {
  for (final value in values) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value == null) continue;
    final text = value.toString().trim().toLowerCase();
    if (text == 'true' || text == '1') return true;
    if (text == 'false' || text == '0') return false;
  }
  return null;
}

int _intFromAny(List<dynamic> values) {
  return _intOrNullFromAny(values) ?? 0;
}

int? _intOrNullFromAny(List<dynamic> values) {
  for (final value in values) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value == null) continue;
    final parsed = int.tryParse(value.toString());
    if (parsed != null) return parsed;
  }
  return null;
}

double? _doubleOrNullFromAny(List<dynamic> values) {
  for (final value in values) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    if (value == null) continue;
    final parsed = double.tryParse(value.toString());
    if (parsed != null) return parsed;
  }
  return null;
}

String _stringFromAny(List<dynamic> values) {
  return _stringOrNullFromAny(values) ?? '';
}

String? _stringOrNullFromAny(List<dynamic> values) {
  for (final value in values) {
    if (value is Map) {
      final map = value.map((k, v) => MapEntry(k.toString(), v));
      final hasValidFlag = map.containsKey('valid') || map.containsKey('Valid');
      final isValid = _boolFromAny([
        map['valid'],
        map['Valid'],
      ], fallback: true);
      if (hasValidFlag && !isValid) {
        continue;
      }
      final nested = _stringOrNullFromAny([
        map['String'],
        map['string'],
        map['value'],
        map['Value'],
        map['text'],
        map['name'],
        map['description'],
        map['url'],
      ]);
      if (nested != null && nested.isNotEmpty) {
        return nested;
      }
      continue;
    }
    final text = value?.toString().trim();
    if (text != null && text.isNotEmpty) {
      return text;
    }
  }
  return null;
}

DateTime? _dateFromAny(List<dynamic> values) {
  for (final value in values) {
    if (value == null) continue;
    if (value is DateTime) return value;
    final parsed = DateTime.tryParse(value.toString());
    if (parsed != null) return parsed;
  }
  return null;
}

NearbyConnectionStatus _parseNearbyConnectionStatus(String? raw) {
  switch ((raw ?? '').trim().toUpperCase()) {
    case 'ACTIVE':
      return NearbyConnectionStatus.active;
    case 'PENDING_OUTGOING':
      return NearbyConnectionStatus.pendingOutgoing;
    case 'PENDING_INCOMING':
      return NearbyConnectionStatus.pendingIncoming;
    case 'REJECTED':
      return NearbyConnectionStatus.rejected;
    default:
      return NearbyConnectionStatus.none;
  }
}

CommunityReaction? _reactionFromAny(List<dynamic> values) {
  for (final value in values) {
    if (value == null) continue;
    if (value is CommunityReaction) return value;
    if (value is Map) {
      final valid = _boolFromAny([
        value['valid'],
        value['Valid'],
      ], fallback: true);
      if (!valid) continue;
      final nested = _stringOrNullFromAny([
        value['String'],
        value['string'],
        value['reaction_type'],
        value['reaction'],
      ]);
      final parsedNested = _reactionFromAny([nested]);
      if (parsedNested != null) return parsedNested;
      continue;
    }
    final normalized = value.toString().trim().toUpperCase();
    if (normalized == 'LIKE') return CommunityReaction.like;
    if (normalized == 'DISLIKE') return CommunityReaction.dislike;
  }
  return null;
}
