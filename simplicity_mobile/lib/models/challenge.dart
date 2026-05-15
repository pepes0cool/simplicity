class ChallengeSummary {
  final int id;
  final String slug;
  final String title;
  final String? description;
  final String kind;
  final String cadence;
  final String visibility;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final bool isActive;
  final int participantCount;
  final bool joined;
  final String? rewardTitle;
  final String? rewardDescription;
  final List<ChallengeRewardDefinition> rewards;
  final int? discussionForumId;

  const ChallengeSummary({
    required this.id,
    required this.slug,
    required this.title,
    required this.description,
    required this.kind,
    required this.cadence,
    required this.visibility,
    required this.startsAt,
    required this.endsAt,
    required this.isActive,
    required this.participantCount,
    required this.joined,
    required this.rewardTitle,
    required this.rewardDescription,
    required this.rewards,
    required this.discussionForumId,
  });

  factory ChallengeSummary.fromMap(Map<String, dynamic> json) {
    return ChallengeSummary(
      id: _intFromAny([json['id']]),
      slug: _stringFromAny([json['slug']]),
      title: _stringFromAny([json['title']]),
      description: _stringOrNullFromAny([json['description']]),
      kind: _stringFromAny([json['kind']]),
      cadence: _stringFromAny([json['cadence']]),
      visibility: _stringFromAny([json['visibility']]),
      startsAt: _dateFromAny([json['starts_at']]),
      endsAt: _dateFromAny([json['ends_at']]),
      isActive: _boolFromAny([json['is_active']], fallback: false),
      participantCount: _intFromAny([json['participant_count']]),
      joined: _boolFromAny([json['joined']], fallback: false),
      rewardTitle: _stringOrNullFromAny([json['reward_title']]),
      rewardDescription: _stringOrNullFromAny([json['reward_description']]),
      rewards: _rewardDefinitionsFromAny(json['rewards']),
      discussionForumId: _intOrNullFromAny([json['discussion_forum_id']]),
    );
  }

  ChallengeSummary copyWith({
    int? participantCount,
    bool? joined,
    String? rewardTitle,
    String? rewardDescription,
    List<ChallengeRewardDefinition>? rewards,
    int? discussionForumId,
  }) {
    return ChallengeSummary(
      id: id,
      slug: slug,
      title: title,
      description: description,
      kind: kind,
      cadence: cadence,
      visibility: visibility,
      startsAt: startsAt,
      endsAt: endsAt,
      isActive: isActive,
      participantCount: participantCount ?? this.participantCount,
      joined: joined ?? this.joined,
      rewardTitle: rewardTitle ?? this.rewardTitle,
      rewardDescription: rewardDescription ?? this.rewardDescription,
      rewards: rewards ?? this.rewards,
      discussionForumId: discussionForumId ?? this.discussionForumId,
    );
  }

  String get cadenceLabel {
    switch (cadence.toUpperCase()) {
      case 'DAILY':
        return 'Daily';
      case 'WEEKLY':
        return 'Weekly';
      case 'MONTHLY':
        return 'Monthly';
      default:
        return cadence;
    }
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
  final List<ChallengeGrantedReward> grantedRewards;

  const ChallengeCheckinResult({
    required this.challengeId,
    required this.checkinDate,
    required this.value,
    required this.streakDays,
    required this.totalValue,
    required this.grantedRewards,
  });

  factory ChallengeCheckinResult.fromMap(Map<String, dynamic> json) {
    return ChallengeCheckinResult(
      challengeId: _intFromAny([json['challenge_id'], json['id']]),
      checkinDate: _dateFromAny([json['checkin_date']]),
      value: _intFromAny([json['value']]),
      streakDays: _intFromAny([json['streak_days'], json['checkin_days']]),
      totalValue: _intFromAny([json['total_value']]),
      grantedRewards: _grantedRewardsFromAny(json['granted_rewards']),
    );
  }
}

class ChallengeProgress {
  final int challengeId;
  final bool joined;
  final int checkinDays;
  final int totalValue;
  final int participantCount;
  final bool hasCheckedInToday;
  final DateTime? lastCheckinDate;
  final List<ChallengeRecentCheckin> recentCheckins;

  const ChallengeProgress({
    required this.challengeId,
    required this.joined,
    required this.checkinDays,
    required this.totalValue,
    required this.participantCount,
    required this.hasCheckedInToday,
    required this.lastCheckinDate,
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
      hasCheckedInToday: _boolFromAny([
        json['has_checked_in_today'],
      ], fallback: false),
      lastCheckinDate: _dateFromAny([json['last_checkin_date']]),
      recentCheckins: recent,
    );
  }
}

class ChallengeRewardInfo {
  final String? title;
  final String? description;

  const ChallengeRewardInfo({required this.title, required this.description});

  factory ChallengeRewardInfo.fromMap(Map<String, dynamic> json) {
    return ChallengeRewardInfo(
      title: _stringOrNullFromAny([json['title']]),
      description: _stringOrNullFromAny([json['description']]),
    );
  }
}

class ChallengeDiscussionLink {
  final int forumId;
  final String forumName;

  const ChallengeDiscussionLink({
    required this.forumId,
    required this.forumName,
  });

  factory ChallengeDiscussionLink.fromMap(Map<String, dynamic> json) {
    return ChallengeDiscussionLink(
      forumId: _intFromAny([json['forum_id'], json['id']]),
      forumName: _stringFromAny([json['forum_name'], json['name']]),
    );
  }
}

class ChallengeDetail {
  final ChallengeSummary challenge;
  final ChallengeRewardInfo? reward;
  final List<ChallengeRewardDefinition> rewards;
  final ChallengeDiscussionLink? discussion;
  final ChallengeProgress progress;
  final List<ChallengeLeaderboardEntry> leaderboardPreview;

  const ChallengeDetail({
    required this.challenge,
    required this.reward,
    required this.rewards,
    required this.discussion,
    required this.progress,
    required this.leaderboardPreview,
  });

  factory ChallengeDetail.fromMap(Map<String, dynamic> json) {
    final rewardRaw = json['reward'];
    final discussionRaw = json['discussion'];
    final previewRaw = json['leaderboard_preview'];
    return ChallengeDetail(
      challenge: ChallengeSummary.fromMap(
        (json['challenge'] as Map<String, dynamic>? ?? const {}),
      ),
      reward: rewardRaw is Map<String, dynamic>
          ? ChallengeRewardInfo.fromMap(rewardRaw)
          : null,
      rewards: _rewardDefinitionsFromAny(json['rewards']),
      discussion: discussionRaw is Map<String, dynamic>
          ? ChallengeDiscussionLink.fromMap(discussionRaw)
          : null,
      progress: ChallengeProgress.fromMap(
        (json['progress'] as Map<String, dynamic>? ?? const {}),
      ),
      leaderboardPreview: previewRaw is List
          ? previewRaw
                .whereType<Map<String, dynamic>>()
                .map(ChallengeLeaderboardEntry.fromMap)
                .toList(growable: false)
          : const [],
    );
  }
}

class ChallengeRewardDefinition {
  final int id;
  final String title;
  final String? description;
  final String triggerType;
  final int? triggerThreshold;
  final String rewardType;
  final String featureKey;
  final String featureDisplayName;
  final int? durationDays;
  final int? durationHours;
  final int? creditAmount;
  final int progressCurrent;
  final int progressTarget;
  final bool eligible;
  final bool claimed;
  final DateTime? claimedAt;
  final DateTime? grantedExpiresAt;
  final int? grantedCredits;

  const ChallengeRewardDefinition({
    required this.id,
    required this.title,
    required this.description,
    required this.triggerType,
    required this.triggerThreshold,
    required this.rewardType,
    required this.featureKey,
    required this.featureDisplayName,
    required this.durationDays,
    required this.durationHours,
    required this.creditAmount,
    required this.progressCurrent,
    required this.progressTarget,
    required this.eligible,
    required this.claimed,
    required this.claimedAt,
    required this.grantedExpiresAt,
    required this.grantedCredits,
  });

  factory ChallengeRewardDefinition.fromMap(Map<String, dynamic> json) {
    return ChallengeRewardDefinition(
      id: _intFromAny([json['id']]),
      title: _stringFromAny([json['title']]),
      description: _stringOrNullFromAny([json['description']]),
      triggerType: _stringFromAny([json['trigger_type']]),
      triggerThreshold: _intOrNullFromAny([json['trigger_threshold']]),
      rewardType: _stringFromAny([json['reward_type']]),
      featureKey: _stringFromAny([json['feature_key']]),
      featureDisplayName: _stringFromAny([
        json['feature_display_name'],
        json['feature_key'],
      ]),
      durationDays: _intOrNullFromAny([json['duration_days']]),
      durationHours: _intOrNullFromAny([json['duration_hours']]),
      creditAmount: _intOrNullFromAny([json['credit_amount']]),
      progressCurrent: _intFromAny([json['progress_current']]),
      progressTarget: _intFromAny([json['progress_target']]),
      eligible: _boolFromAny([json['eligible']], fallback: false),
      claimed: _boolFromAny([json['claimed']], fallback: false),
      claimedAt: _dateFromAny([json['claimed_at']]),
      grantedExpiresAt: _dateFromAny([json['granted_expires_at']]),
      grantedCredits: _intOrNullFromAny([json['granted_credits']]),
    );
  }

  bool get isFeatureUnlock => rewardType.toUpperCase() == 'FEATURE_UNLOCK';

  bool get isAiCredits => rewardType.toUpperCase() == 'AI_CREDITS';

  String get milestoneLabel {
    switch (triggerType.toUpperCase()) {
      case 'CHECKIN_DAYS':
        final target = progressTarget > 0
            ? progressTarget
            : (triggerThreshold ?? progressCurrent);
        return '$target check-in day${target == 1 ? '' : 's'}';
      case 'TOTAL_VALUE':
        final target = progressTarget > 0
            ? progressTarget
            : (triggerThreshold ?? progressCurrent);
        return '$target total progress';
      case 'CHALLENGE_COMPLETION':
        final target = progressTarget > 0 ? progressTarget : triggerThreshold;
        return target == null || target <= 0
            ? 'Complete the challenge'
            : 'Complete $target challenge day${target == 1 ? '' : 's'}';
      default:
        return triggerType;
    }
  }

  String get rewardLabel {
    if (isFeatureUnlock) {
      if (durationDays != null && durationDays! > 0) {
        return '$featureDisplayName for $durationDays day${durationDays == 1 ? '' : 's'}';
      }
      if (durationHours != null && durationHours! > 0) {
        return '$featureDisplayName for $durationHours hour${durationHours == 1 ? '' : 's'}';
      }
      return featureDisplayName;
    }
    final credits = creditAmount ?? grantedCredits ?? 0;
    return '$credits ${featureDisplayName.toLowerCase()} credit${credits == 1 ? '' : 's'}';
  }
}

class ChallengeGrantedReward {
  final int id;
  final String title;
  final String? description;
  final String rewardType;
  final String featureKey;
  final String featureDisplayName;
  final DateTime? grantedExpiresAt;
  final int? grantedCredits;

  const ChallengeGrantedReward({
    required this.id,
    required this.title,
    required this.description,
    required this.rewardType,
    required this.featureKey,
    required this.featureDisplayName,
    required this.grantedExpiresAt,
    required this.grantedCredits,
  });

  factory ChallengeGrantedReward.fromMap(Map<String, dynamic> json) {
    return ChallengeGrantedReward(
      id: _intFromAny([json['id']]),
      title: _stringFromAny([json['title']]),
      description: _stringOrNullFromAny([json['description']]),
      rewardType: _stringFromAny([json['reward_type']]),
      featureKey: _stringFromAny([json['feature_key']]),
      featureDisplayName: _stringFromAny([
        json['feature_display_name'],
        json['feature_key'],
      ]),
      grantedExpiresAt: _dateFromAny([json['granted_expires_at']]),
      grantedCredits: _intOrNullFromAny([json['granted_credits']]),
    );
  }

  bool get isFeatureUnlock => rewardType.toUpperCase() == 'FEATURE_UNLOCK';

  String get rewardLabel {
    if (isFeatureUnlock) {
      return featureDisplayName;
    }
    final credits = grantedCredits ?? 0;
    return '$credits ${featureDisplayName.toLowerCase()} credit${credits == 1 ? '' : 's'}';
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

List<ChallengeRewardDefinition> _rewardDefinitionsFromAny(dynamic value) {
  if (value is! List) return const <ChallengeRewardDefinition>[];
  return value
      .whereType<Map>()
      .map(
        (item) => ChallengeRewardDefinition.fromMap(
          item.map((key, value) => MapEntry(key.toString(), value)),
        ),
      )
      .toList(growable: false);
}

List<ChallengeGrantedReward> _grantedRewardsFromAny(dynamic value) {
  if (value is! List) return const <ChallengeGrantedReward>[];
  return value
      .whereType<Map>()
      .map(
        (item) => ChallengeGrantedReward.fromMap(
          item.map((key, value) => MapEntry(key.toString(), value)),
        ),
      )
      .toList(growable: false);
}
