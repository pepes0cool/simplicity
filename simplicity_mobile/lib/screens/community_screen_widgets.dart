part of 'community_screen.dart';

class _CommunityTabSelector extends StatelessWidget {
  final _CommunityTab activeTab;
  final ValueChanged<_CommunityTab> onSelect;

  const _CommunityTabSelector({
    required this.activeTab,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xxs),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.r16),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TabChip(
              label: 'Forum',
              selected: activeTab == _CommunityTab.forum,
              onTap: () => onSelect(_CommunityTab.forum),
            ),
          ),
          const SizedBox(width: AppSpacing.xxs),
          Expanded(
            child: _TabChip(
              label: 'Nearby',
              selected: activeTab == _CommunityTab.nearby,
              onTap: () => onSelect(_CommunityTab.nearby),
            ),
          ),
          const SizedBox(width: AppSpacing.xxs),
          Expanded(
            child: _TabChip(
              label: 'Requests',
              selected: activeTab == _CommunityTab.requests,
              onTap: () => onSelect(_CommunityTab.requests),
            ),
          ),
          const SizedBox(width: AppSpacing.xxs),
          Expanded(
            child: _TabChip(
              label: 'Chats',
              selected: activeTab == _CommunityTab.chats,
              onTap: () => onSelect(_CommunityTab.chats),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConnectionChatTile extends StatelessWidget {
  final ActiveConnection connection;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _ConnectionChatTile({
    required this.connection,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final hasUnread = connection.unreadCount > 0;

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.sm,
          horizontal: AppSpacing.xxs,
        ),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                ClipOval(
                  child: AppNetworkImage(
                    imageUrl: connection.profilePictureUrl,
                    width: 48,
                    height: 48,
                    fallback: Container(
                      width: 48,
                      height: 48,
                      color: AppColors.inputBackground,
                      child: const Icon(
                        Icons.person_outline_rounded,
                        color: Colors.white70,
                        size: 24,
                      ),
                    ),
                  ),
                ),
                if (hasUnread)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                        border: Border.all(
                          color: AppColors.scaffold,
                          width: 1.5,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          connection.unreadCount > 99
                              ? '99+'
                              : '${connection.unreadCount}',
                          style: const TextStyle(
                            fontFamily: 'Barlow',
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          connection.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodyStrong.copyWith(
                            fontWeight: hasUnread
                                ? FontWeight.w700
                                : FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      if (connection.lastMessageAt != null) ...[
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          _formatMessageTime(connection.lastMessageAt!),
                          style: AppTextStyles.caption.copyWith(
                            fontSize: 11,
                            color: hasUnread
                                ? AppColors.primary
                                : AppColors.textMuted,
                            fontWeight: hasUnread
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  if (connection.role != null && connection.role!.isNotEmpty)
                    Text(
                      connection.role!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  if (connection.lastMessageText != null &&
                      connection.lastMessageText!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      connection.isLastMessageMine
                          ? 'You: ${connection.lastMessageText!}'
                          : connection.lastMessageText!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        color: hasUnread
                            ? AppColors.textSecondary
                            : AppColors.textMuted,
                        fontWeight: hasUnread
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ] else
                    Text(
                      'Tap to start chatting',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textHint,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textMuted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  String _formatMessageTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);

    if (diff.inDays == 0) {
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return '$h:$m';
    }
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) {
      const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      return days[dt.weekday - 1];
    }
    const months = [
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
    return '${months[dt.month - 1]} ${dt.day}';
  }
}

class _TabChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _TabChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.2)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(
            color: selected
                ? AppColors.primary.withValues(alpha: 0.9)
                : Colors.transparent,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          softWrap: false,
          // Opt out of system text-scale so the chip height stays fixed
          // across all accessibility text-scale settings. This is standard
          // Flutter practice for fixed-size UI chrome.
          textScaler: TextScaler.noScaling,
          style: AppTextStyles.bodyStrong.copyWith(
            fontSize: 13,
            color: selected ? AppColors.primary : Colors.white70,
          ),
        ),
      ),
    );
  }
}

class _StateMessage extends StatelessWidget {
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _StateMessage({required this.message, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(
                color: AppColors.textSecondary,
                height: 1.35,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.sm),
              TextButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

class _ChallengeProgressSheet extends StatelessWidget {
  final ChallengeSummary challenge;
  final ChallengeProgress progress;

  const _ChallengeProgressSheet({
    required this.challenge,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.sheetBackground,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.xxxl),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              challenge.title,
              style: AppTextStyles.sectionTitle.copyWith(fontSize: 18),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              progress.joined ? 'Joined' : 'Not joined',
              style: AppTextStyles.caption.copyWith(color: Colors.white70),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                _MetricChip(
                  label: 'Check-in days',
                  value: '${progress.checkinDays}',
                ),
                _MetricChip(
                  label: 'Total value',
                  value: '${progress.totalValue}',
                ),
                _MetricChip(
                  label: 'Participants',
                  value: '${progress.participantCount}',
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Recent check-ins',
              style: AppTextStyles.bodyStrong.copyWith(fontSize: 14),
            ),
            const SizedBox(height: AppSpacing.xs),
            if (progress.recentCheckins.isEmpty)
              Text(
                'No check-ins yet.',
                style: AppTextStyles.caption.copyWith(color: Colors.white70),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: progress.recentCheckins.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (context, index) {
                    final item = progress.recentCheckins[index];
                    return Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadii.lg),
                        border: Border.all(
                          color: AppColors.border.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _formatCompactDate(item.checkinDate),
                              style: AppTextStyles.caption.copyWith(
                                color: Colors.white70,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            'Value: ${item.value}',
                            style: AppTextStyles.caption.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ChallengeLeaderboardSheet extends StatelessWidget {
  final ChallengeSummary challenge;
  final List<ChallengeLeaderboardEntry> entries;

  const _ChallengeLeaderboardSheet({
    required this.challenge,
    required this.entries,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.sheetBackground,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.xxxl),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${challenge.title} Leaderboard',
              style: AppTextStyles.sectionTitle.copyWith(fontSize: 18),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (entries.isEmpty)
              Text(
                'No check-ins yet.',
                style: AppTextStyles.caption.copyWith(color: Colors.white70),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: entries.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    return Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadii.lg),
                        border: Border.all(
                          color: AppColors.border.withValues(alpha: 0.6),
                        ),
                      ),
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
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            '${entry.checkinDays}d • ${entry.totalValue}',
                            style: AppTextStyles.caption.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  final String label;
  final String value;

  const _MetricChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTextStyles.caption.copyWith(color: Colors.white60),
          ),
          Text(value, style: AppTextStyles.bodyStrong),
        ],
      ),
    );
  }
}

String _formatCompactDate(DateTime? value) {
  if (value == null) return '-';
  final month = value.month.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  return '${value.year}-$month-$day';
}
