import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/challenge.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:simplicity_mobile/widgets/app_state_widgets.dart';

class ChallengeDetailScreenResult {
  final int? openDiscussionForumId;

  const ChallengeDetailScreenResult({this.openDiscussionForumId});

  const ChallengeDetailScreenResult.openDiscussion(int forumId)
    : openDiscussionForumId = forumId;
}

class ChallengeDetailScreen extends StatefulWidget {
  final ChallengeSummary challenge;

  const ChallengeDetailScreen({super.key, required this.challenge});

  @override
  State<ChallengeDetailScreen> createState() => _ChallengeDetailScreenState();
}

class _ChallengeDetailScreenState extends State<ChallengeDetailScreen> {
  static const List<String> _months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  ChallengeDetail? _detail;
  bool _loading = true;
  bool _joining = false;
  bool _checkingIn = false;
  String? _errorMessage;
  List<ChallengeGrantedReward> _latestGrantedRewards = const [];

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  Future<void> _loadDetail({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _errorMessage = null;
      });
    } else {
      setState(() => _errorMessage = null);
    }
    try {
      final detail = await ApiService.getChallengeDetail(widget.challenge.id);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = 'Unable to load challenge details. $error';
      });
    }
  }

  Future<void> _joinChallenge() async {
    if (_joining) return;
    setState(() => _joining = true);
    try {
      await ApiService.joinChallenge(widget.challenge.id);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Challenge joined.')));
      await _loadDetail(silent: true);
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to join challenge right now. $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _joining = false);
      }
    }
  }

  Future<void> _checkIn() async {
    if (_checkingIn) return;
    setState(() => _checkingIn = true);
    try {
      final result = await ApiService.checkinChallenge(
        challengeId: widget.challenge.id,
      );
      if (!mounted) return;
      setState(() {
        _latestGrantedRewards = result.grantedRewards;
      });
      final rewardSuffix = result.grantedRewards.isEmpty
          ? ''
          : ' Rewards unlocked: ${result.grantedRewards.map((reward) => reward.title).join(', ')}.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Check-in recorded. ${result.streakDays} check-in days so far.$rewardSuffix',
          ),
        ),
      );
      await _loadDetail(silent: true);
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to check in right now. $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _checkingIn = false);
      }
    }
  }

  void _openDiscussion(int forumId) {
    Navigator.of(
      context,
    ).pop(ChallengeDetailScreenResult.openDiscussion(forumId));
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Challenge',
          style: TextStyle(
            fontFamily: 'Barlow',
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
      body: SafeArea(
        child: _loading
            ? const AppLoadingState(label: 'Loading challenge...')
            : detail == null
            ? _buildErrorState()
            : RefreshIndicator(
                onRefresh: () => _loadDetail(silent: true),
                color: AppColors.primary,
                backgroundColor: AppColors.surface,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    _buildHero(detail),
                    const SizedBox(height: AppSpacing.md),
                    _buildActionBar(detail),
                    if (_latestGrantedRewards.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      _buildLatestRewardsCard(_latestGrantedRewards),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    _buildProgressCard(detail),
                    if (detail.reward != null || detail.rewards.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      _buildRewardCard(detail),
                    ],
                    if (detail.discussion != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      _buildDiscussionCard(detail.discussion!),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    _buildLeaderboardPreview(detail),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        child: AppStateCard(
          icon: Icons.emoji_events_outlined,
          title: 'Unable to load challenge',
          message:
              _errorMessage ?? 'Challenge details are not available right now.',
          actionLabel: 'Try again',
          onAction: _loadDetail,
          isError: true,
          crossAxisAlignment: CrossAxisAlignment.center,
        ),
      ),
    );
  }

  Widget _buildHero(ChallengeDetail detail) {
    final challenge = detail.challenge;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.xl),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF381018), Color(0xFF17171A)],
        ),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              _buildPill(challenge.cadenceLabel),
              _buildPill(challenge.kind.replaceAll('_', ' ')),
              _buildPill('${challenge.participantCount} participants'),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            challenge.title,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontWeight: FontWeight.w800,
              fontSize: 24,
              color: Colors.white,
            ),
          ),
          if ((challenge.description ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              challenge.description!,
              style: AppTextStyles.body.copyWith(color: Colors.white70),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${_cadenceHint(challenge.cadence)} • ${_dateRangeLabel(challenge.startsAt, challenge.endsAt)}',
            style: AppTextStyles.caption.copyWith(color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Widget _buildActionBar(ChallengeDetail detail) {
    final joined = detail.progress.joined;
    final checkInDisabled = !joined || detail.progress.hasCheckedInToday;
    final secondaryText = !joined
        ? 'Join to start checking in.'
        : detail.progress.hasCheckedInToday
        ? 'Today is already checked in.'
        : 'Ready for your next check-in.';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            joined ? 'You are participating' : 'You have not joined yet',
            style: AppTextStyles.bodyStrong.copyWith(fontSize: 16),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            secondaryText,
            style: AppTextStyles.caption.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: joined || _joining ? null : _joinChallenge,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      disabledBackgroundColor: Colors.white10,
                      textStyle: AppTextStyles.bodyStrong,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(_joining ? 'Joining...' : 'Join'),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: checkInDisabled || _checkingIn ? null : _checkIn,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      textStyle: AppTextStyles.bodyStrong,
                      side: BorderSide(
                        color: AppColors.border.withValues(alpha: 0.7),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _checkingIn
                            ? 'Checking in...'
                            : detail.progress.hasCheckedInToday
                            ? 'Checked in'
                            : 'Check in',
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProgressCard(ChallengeDetail detail) {
    final progress = detail.progress;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Progress',
            style: AppTextStyles.sectionTitle.copyWith(fontSize: 16),
          ),
          const SizedBox(height: AppSpacing.sm),
          LayoutBuilder(
            builder: (context, constraints) {
              final tileWidth = (constraints.maxWidth - AppSpacing.sm) / 2;
              return Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  _buildMetricTile(
                    'Check-in days',
                    '${progress.checkinDays}',
                    width: tileWidth,
                  ),
                  _buildMetricTile(
                    'Total value',
                    '${progress.totalValue}',
                    width: tileWidth,
                  ),
                  _buildMetricTile(
                    'Last check-in',
                    progress.lastCheckinDate == null
                        ? 'Not yet'
                        : _formatDate(progress.lastCheckinDate!),
                    width: tileWidth,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Recent activity',
            style: AppTextStyles.bodyStrong.copyWith(fontSize: 14),
          ),
          const SizedBox(height: AppSpacing.xs),
          if (progress.recentCheckins.isEmpty)
            Text(
              'No check-ins yet.',
              style: AppTextStyles.caption.copyWith(color: Colors.white70),
            )
          else
            ...progress.recentCheckins
                .take(5)
                .map(
                  (checkin) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _formatDate(checkin.checkinDate),
                            style: AppTextStyles.caption.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                        ),
                        Text(
                          'Value ${checkin.value}',
                          style: AppTextStyles.caption.copyWith(
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildLatestRewardsCard(List<ChallengeGrantedReward> rewards) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFF112516),
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Rewards unlocked',
            style: AppTextStyles.sectionTitle.copyWith(fontSize: 16),
          ),
          const SizedBox(height: AppSpacing.xs),
          ...rewards.map(_buildGrantedRewardLine),
        ],
      ),
    );
  }

  Widget _buildRewardCard(ChallengeDetail detail) {
    final reward = detail.reward;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFF19141A),
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            reward?.title ?? 'Reward milestones',
            style: AppTextStyles.sectionTitle.copyWith(fontSize: 16),
          ),
          if ((reward?.description ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              reward!.description!,
              style: AppTextStyles.body.copyWith(color: Colors.white70),
            ),
          ],
          if (detail.rewards.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            ...detail.rewards.map(_buildRewardMilestoneTile),
          ],
        ],
      ),
    );
  }

  Widget _buildRewardMilestoneTile(ChallengeRewardDefinition reward) {
    final statusText = reward.claimed
        ? reward.isFeatureUnlock && reward.grantedExpiresAt != null
              ? 'Unlocked until ${_formatDateTime(reward.grantedExpiresAt!)}'
              : reward.grantedCredits != null
              ? '${reward.grantedCredits} credit${reward.grantedCredits == 1 ? '' : 's'} granted'
              : 'Reward claimed'
        : reward.progressTarget > 0
        ? '${reward.progressCurrent}/${reward.progressTarget}'
        : 'In progress';

    return Container(
      margin: const EdgeInsets.only(top: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.scaffold.withValues(alpha: 0.38),
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(
          color: reward.claimed
              ? AppColors.success.withValues(alpha: 0.35)
              : AppColors.border.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  reward.title,
                  style: AppTextStyles.bodyStrong.copyWith(fontSize: 14),
                ),
              ),
              _buildRewardStatusChip(reward),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '${reward.milestoneLabel} • ${reward.rewardLabel}',
            style: AppTextStyles.caption.copyWith(color: Colors.white70),
          ),
          if ((reward.description ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              reward.description!,
              style: AppTextStyles.caption.copyWith(color: Colors.white60),
            ),
          ],
          const SizedBox(height: AppSpacing.xxs),
          Text(
            statusText,
            style: AppTextStyles.caption.copyWith(
              color: reward.claimed ? AppColors.success : Colors.white60,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRewardStatusChip(ChallengeRewardDefinition reward) {
    final color = reward.claimed
        ? AppColors.success
        : reward.eligible
        ? AppColors.primary
        : Colors.white54;
    final label = reward.claimed
        ? 'Claimed'
        : reward.eligible
        ? 'Ready'
        : 'Locked';
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildGrantedRewardLine(ChallengeGrantedReward reward) {
    final detail = reward.isFeatureUnlock && reward.grantedExpiresAt != null
        ? '${reward.featureDisplayName} until ${_formatDateTime(reward.grantedExpiresAt!)}'
        : reward.grantedCredits != null
        ? '${reward.grantedCredits} ${reward.featureDisplayName.toLowerCase()} credit${reward.grantedCredits == 1 ? '' : 's'}'
        : reward.featureDisplayName;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Text(
        '• $detail',
        style: AppTextStyles.body.copyWith(color: Colors.white70),
      ),
    );
  }

  Widget _buildDiscussionCard(ChallengeDiscussionLink discussion) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Discussion thread',
            style: AppTextStyles.sectionTitle.copyWith(fontSize: 16),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            discussion.forumName,
            style: AppTextStyles.bodyStrong.copyWith(fontSize: 15),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            'Use the discussion thread for check-ins, tips, questions, and recaps.',
            style: AppTextStyles.body.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: AppSpacing.sm),
          FilledButton.tonal(
            onPressed: () => _openDiscussion(discussion.forumId),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary.withValues(alpha: 0.18),
              foregroundColor: Colors.white,
            ),
            child: const Text('Open discussion'),
          ),
        ],
      ),
    );
  }

  Widget _buildLeaderboardPreview(ChallengeDetail detail) {
    final preview = detail.leaderboardPreview;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Leaderboard preview',
            style: AppTextStyles.sectionTitle.copyWith(fontSize: 16),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (preview.isEmpty)
            Text(
              'No leaderboard entries yet. Be the first to check in.',
              style: AppTextStyles.caption.copyWith(color: Colors.white70),
            )
          else
            ...preview.map(
              (entry) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Row(
                  children: [
                    Text(
                      '#${entry.rank}',
                      style: AppTextStyles.bodyStrong.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        entry.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyStrong,
                      ),
                    ),
                    Text(
                      '${entry.checkinDays}d • ${entry.totalValue}',
                      style: AppTextStyles.caption.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPill(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: Colors.white12),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption.copyWith(
          color: Colors.white70,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildMetricTile(String label, String value, {double? width}) {
    return Container(
      width: width,
      constraints: const BoxConstraints(minHeight: 112),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption.copyWith(color: Colors.white60),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodyStrong,
          ),
        ],
      ),
    );
  }

  String _cadenceHint(String cadence) {
    switch (cadence.toUpperCase()) {
      case 'DAILY':
        return 'Check in every day';
      case 'WEEKLY':
        return 'Stay active through the week';
      case 'MONTHLY':
        return 'Build consistency across the month';
      default:
        return cadence;
    }
  }

  String _dateRangeLabel(DateTime? startsAt, DateTime? endsAt) {
    if (startsAt == null || endsAt == null) return 'Schedule to be announced';
    return '${_formatDate(startsAt)} - ${_formatDate(endsAt)}';
  }

  String _formatDate(DateTime? value) {
    if (value == null) return 'Unknown';
    final local = value.toLocal();
    return '${_months[local.month - 1]} ${local.day}';
  }

  String _formatDateTime(DateTime value) {
    final local = value.toLocal();
    final minute = local.minute.toString().padLeft(2, '0');
    return '${_months[local.month - 1]} ${local.day}, ${local.year} at ${local.hour}:$minute';
  }
}
