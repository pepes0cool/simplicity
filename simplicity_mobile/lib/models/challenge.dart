class ChallengeSummary {
  final int id;
  final String slug;
  final String title;
  final String? description;
  final String kind;
  final String visibility;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final bool isActive;
  final int participantCount;
  final bool joined;

  const ChallengeSummary({
    required this.id,
    required this.slug,
    required this.title,
    required this.description,
    required this.kind,
    required this.visibility,
    required this.startsAt,
    required this.endsAt,
    required this.isActive,
    required this.participantCount,
    required this.joined,
  });

  factory ChallengeSummary.fromMap(Map<String, dynamic> json) {
    return ChallengeSummary(
      id: _intFromAny([json['id']]),
      slug: _stringFromAny([json['slug']]),
      title: _stringFromAny([json['title']]),
      description: _stringOrNullFromAny([json['description']]),
      kind: _stringFromAny([json['kind']]),
      visibility: _stringFromAny([json['visibility']]),
      startsAt: _dateFromAny([json['starts_at']]),
      endsAt: _dateFromAny([json['ends_at']]),
      isActive: _boolFromAny([json['is_active']], fallback: false),
      participantCount: _intFromAny([json['participant_count']]),
      joined: _boolFromAny([json['joined']], fallback: false),
    );
  }

  ChallengeSummary copyWith({int? participantCount, bool? joined}) {
    return ChallengeSummary(
      id: id,
      slug: slug,
      title: title,
      description: description,
      kind: kind,
      visibility: visibility,
      startsAt: startsAt,
      endsAt: endsAt,
      isActive: isActive,
      participantCount: participantCount ?? this.participantCount,
      joined: joined ?? this.joined,
    );
  }
}

class ChallengeJoinResult {
  final int challengeId;
  final bool joined;
  final int participantCount;

  const ChallengeJoinResult({
    required this.challengeId,
    required this.joined,
    required this.participantCount,
  });

  factory ChallengeJoinResult.fromMap(Map<String, dynamic> json) {
    return ChallengeJoinResult(
      challengeId: _intFromAny([json['challenge_id'], json['id']]),
      joined: _boolFromAny([json['joined']], fallback: true),
      participantCount: _intFromAny([json['participant_count']]),
    );
  }
}

class ChallengeCheckinResult {
  final int challengeId;
  final DateTime? checkinDate;
  final int value;
  final int streakDays;
  final int totalValue;

  const ChallengeCheckinResult({
    required this.challengeId,
    required this.checkinDate,
    required this.value,
    required this.streakDays,
    required this.totalValue,
  });

  factory ChallengeCheckinResult.fromMap(Map<String, dynamic> json) {
    return ChallengeCheckinResult(
      challengeId: _intFromAny([json['challenge_id'], json['id']]),
      checkinDate: _dateFromAny([json['checkin_date']]),
      value: _intFromAny([json['value']]),
      streakDays: _intFromAny([json['streak_days'], json['checkin_days']]),
      totalValue: _intFromAny([json['total_value']]),
    );
  }
}

class ChallengeProgress {
  final int challengeId;
  final bool joined;
  final int checkinDays;
  final int totalValue;
  final int participantCount;
  final List<ChallengeRecentCheckin> recentCheckins;

  const ChallengeProgress({
    required this.challengeId,
    required this.joined,
    required this.checkinDays,
    required this.totalValue,
    required this.participantCount,
    required this.recentCheckins,
  });

  factory ChallengeProgress.fromMap(Map<String, dynamic> json) {
    final rawRecent = json['recent_checkins'];
    final recent = rawRecent is List
        ? rawRecent
              .whereType<Map<String, dynamic>>()
              .map(ChallengeRecentCheckin.fromMap)
              .toList(growable: false)
        : const <ChallengeRecentCheckin>[];
    return ChallengeProgress(
      challengeId: _intFromAny([json['challenge_id'], json['id']]),
      joined: _boolFromAny([json['joined']], fallback: false),
      checkinDays: _intFromAny([json['checkin_days']]),
      totalValue: _intFromAny([json['total_value']]),
      participantCount: _intFromAny([json['participant_count']]),
      recentCheckins: recent,
    );
  }
}

class ChallengeRecentCheckin {
  final DateTime? checkinDate;
  final int value;
  final String? note;
  final DateTime? createdAt;

  const ChallengeRecentCheckin({
    required this.checkinDate,
    required this.value,
    required this.note,
    required this.createdAt,
  });

  factory ChallengeRecentCheckin.fromMap(Map<String, dynamic> json) {
    return ChallengeRecentCheckin(
      checkinDate: _dateFromAny([json['checkin_date']]),
      value: _intFromAny([json['value']]),
      note: _stringOrNullFromAny([json['note']]),
      createdAt: _dateFromAny([json['created_at']]),
    );
  }
}

class ChallengeLeaderboardEntry {
  final int rank;
  final int userId;
  final String firstName;
  final String lastName;
  final String? profilePictureUrl;
  final int checkinDays;
  final int totalValue;
  final DateTime? lastCheckinDate;

  const ChallengeLeaderboardEntry({
    required this.rank,
    required this.userId,
    required this.firstName,
    required this.lastName,
    required this.profilePictureUrl,
    required this.checkinDays,
    required this.totalValue,
    required this.lastCheckinDate,
  });

  String get displayName {
    final full = '$firstName $lastName'.trim();
    if (full.isNotEmpty) return full;
    return 'User #$userId';
  }

  factory ChallengeLeaderboardEntry.fromMap(Map<String, dynamic> json) {
    return ChallengeLeaderboardEntry(
      rank: _intFromAny([json['rank']]),
      userId: _intFromAny([json['user_id'], json['id']]),
      firstName: _stringFromAny([json['first_name']]),
      lastName: _stringFromAny([json['last_name']]),
      profilePictureUrl: _stringOrNullFromAny([json['profile_picture_url']]),
      checkinDays: _intFromAny([json['checkin_days']]),
      totalValue: _intFromAny([json['total_value']]),
      lastCheckinDate: _dateFromAny([json['last_checkin_date']]),
    );
  }
}

bool _boolFromAny(List<dynamic> values, {required bool fallback}) {
  for (final value in values) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value == null) continue;
    final text = value.toString().trim().toLowerCase();
    if (text == 'true' || text == '1') return true;
    if (text == 'false' || text == '0') return false;
  }
  return fallback;
}

int _intFromAny(List<dynamic> values) {
  for (final value in values) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value == null) continue;
    final parsed = int.tryParse(value.toString());
    if (parsed != null) return parsed;
  }
  return 0;
}

String _stringFromAny(List<dynamic> values) {
  return _stringOrNullFromAny(values) ?? '';
}

String? _stringOrNullFromAny(List<dynamic> values) {
  for (final value in values) {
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
