// ignore_for_file: invalid_use_of_protected_member

part of 'community_screen.dart';

extension _CommunityScreenTabs on _CommunityScreenState {
  static const List<String> _challengeCadenceOrder = <String>[
    'DAILY',
    'WEEKLY',
    'MONTHLY',
  ];

  Widget _buildForumTab() {
    if (_forumLoading && _forums.isEmpty) {
      return const AppLoadingState(label: 'Loading community...');
    }

    if (_forumError != null && _forums.isEmpty) {
      return _StateMessage(
        message: _forumError!,
        actionLabel: 'Retry',
        onAction: () => _loadForums(showLoading: true),
        isError: true,
      );
    }

    if (_forums.isEmpty) {
      return const _StateMessage(
        icon: Icons.groups_rounded,
        message: 'No forums available yet.',
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.surface,
      onRefresh: () async {
        await _loadForums(showLoading: false);
        await _loadChallenges(showLoading: false);
        final selected = _selectedForum;
        if (selected != null) {
          await _loadForumPosts(
            forumId: selected.id,
            reset: true,
            showLoading: false,
          );
        }
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.xs,
          AppSpacing.md,
          AppSpacing.md,
        ),
        children: [
          _buildForumHeroCard(),
          const SizedBox(height: AppSpacing.sm),
          _buildForumHeaderControls(),
          const SizedBox(height: AppSpacing.sm),
          _buildChallengesSection(),
          if (_challengeForum != null) ...[
            const SizedBox(height: AppSpacing.sm),
            _buildChallengeCard(_challengeForum!),
          ],
          const SizedBox(height: AppSpacing.md),
          _buildForumPostSectionHeader(),
          const SizedBox(height: AppSpacing.sm),
          if (_postsLoading && _posts.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 32),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            )
          else if (_postsError != null && _posts.isEmpty)
            _StateMessage(
              message: _postsError!,
              actionLabel: 'Retry',
              onAction: () {
                final selected = _selectedForum;
                if (selected != null) {
                  _loadForumPosts(
                    forumId: selected.id,
                    reset: true,
                    showLoading: true,
                  );
                }
              },
              isError: true,
            )
          else if (_posts.isEmpty)
            const _StateMessage(
              icon: Icons.chat_bubble_outline_rounded,
              message: 'No posts yet. Create the first post.',
            )
          else ...[
            if (_postsError != null) ...[
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(AppRadii.lg),
                  border: Border.all(
                    color: AppColors.danger.withValues(alpha: 0.5),
                  ),
                ),
                child: Text(
                  _postsError!,
                  style: AppTextStyles.caption.copyWith(color: Colors.white70),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            for (var i = 0; i < _posts.length; i++) ...[
              ForumPostTile(
                post: _posts[i],
                onTap: () => _openComments(_posts[i]),
                onAuthorTap: _posts[i].userId > 0
                    ? () => _openCompactUserProfile(_posts[i].userId)
                    : null,
                reactionBusy: _reactingPostIds.contains(_posts[i].id),
                onLikeTap: () =>
                    _togglePostReaction(_posts[i], CommunityReaction.like),
                onDislikeTap: () =>
                    _togglePostReaction(_posts[i], CommunityReaction.dislike),
              ),
              if (i != _posts.length - 1) const SizedBox(height: AppSpacing.sm),
            ],
            const SizedBox(height: AppSpacing.sm),
            if (_postsLoadingMore)
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                ),
              )
            else if (_postsHasMore && _selectedForum != null)
              Center(
                child: TextButton(
                  onPressed: () {
                    _loadForumPosts(
                      forumId: _selectedForum!.id,
                      reset: false,
                      showLoading: false,
                    );
                  },
                  child: const Text('Load more'),
                ),
              ),
          ],
          const SizedBox(height: AppSpacing.s40),
        ],
      ),
    );
  }

  Widget _buildForumHeroCard() {
    final selected = _selectedForum;
    final forumName = selected?.name.trim().isNotEmpty == true
        ? selected!.name.trim()
        : 'Community Forum';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.xl),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF301014), Color(0xFF17171B)],
        ),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.forum_outlined,
                  size: 18,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  forumName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.sectionTitle.copyWith(fontSize: 18),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.xxs,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(
                    color: AppColors.border.withValues(alpha: 0.65),
                  ),
                ),
                child: Text(
                  '${selected?.postCount ?? 0} posts',
                  style: AppTextStyles.caption.copyWith(
                    color: Colors.white70,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            'Fast updates from members',
            style: AppTextStyles.caption.copyWith(color: Colors.white60),
          ),
        ],
      ),
    );
  }

  Widget _buildForumHeaderControls() {
    final selected = _selectedForum;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.68)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.panel,
                    borderRadius: BorderRadius.circular(AppRadii.lg),
                    border: Border.all(
                      color: AppColors.border.withValues(alpha: 0.65),
                    ),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: selected?.id,
                      isExpanded: true,
                      dropdownColor: AppColors.surface,
                      iconEnabledColor: Colors.white70,
                      style: AppTextStyles.body.copyWith(color: Colors.white),
                      items: _forums
                          .map(
                            (forum) => DropdownMenuItem<int>(
                              value: forum.id,
                              child: Text(
                                forum.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.body.copyWith(
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          )
                          .toList(growable: false),
                      onChanged: (forumId) {
                        if (forumId == null) return;
                        final forum = _forums.firstWhere(
                          (item) => item.id == forumId,
                          orElse: () => _forums.first,
                        );
                        _selectForum(forum);
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              TextButton.icon(
                onPressed: selected == null ? null : _openCreatePostSheet,
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.lg),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.s10,
                  ),
                ),
                icon: const Icon(Icons.add, size: 18),
                label: const Text(
                  'New post',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildForumPostSectionHeader() {
    return Row(
      children: [
        Text(
          'Latest conversations',
          style: AppTextStyles.sectionTitle.copyWith(fontSize: 15),
        ),
        const Spacer(),
        InkWell(
          onTap: () {
            final selected = _selectedForum;
            if (selected == null) return;
            _loadForumPosts(
              forumId: selected.id,
              reset: true,
              showLoading: true,
            );
          },
          borderRadius: BorderRadius.circular(AppRadii.lg),
          child: const Padding(
            padding: EdgeInsets.all(4),
            child: Icon(Icons.refresh_rounded, size: 16, color: Colors.white70),
          ),
        ),
      ],
    );
  }

  Widget _buildChallengesSection() {
    if (!_showChallenges) {
      return InkWell(
        onTap: () => setState(() => _showChallenges = true),
        borderRadius: BorderRadius.circular(AppRadii.xl),
        child: Ink(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadii.xl),
            border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.emoji_events_outlined,
                color: AppColors.primary,
                size: 18,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Challenges',
                  style: AppTextStyles.sectionTitle.copyWith(fontSize: 16),
                ),
              ),
              Text(
                '${_challenges.length}',
                style: AppTextStyles.caption.copyWith(
                  color: Colors.white70,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: AppSpacing.xxs),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: Colors.white70,
              ),
            ],
          ),
        ),
      );
    }

    if (_challengeLoading && _challenges.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadii.xl),
          border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
        ),
        child: const AppLoadingState(label: 'Loading challenges...'),
      );
    }

    if (_challengeError != null && _challenges.isEmpty) {
      return AppStateCard(
        icon: Icons.emoji_events_outlined,
        title: 'Unable to load challenges',
        message: _challengeError!,
        actionLabel: 'Retry',
        onAction: () => _loadChallenges(showLoading: true),
        isError: true,
        crossAxisAlignment: CrossAxisAlignment.center,
      );
    }

    if (_challenges.isEmpty) {
      return const AppStateCard(
        icon: Icons.emoji_events_outlined,
        title: 'No active challenges',
        message: 'Check back later for new group challenges!',
        crossAxisAlignment: CrossAxisAlignment.center,
      );
    }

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
          Row(
            children: [
              Text(
                'Challenges',
                style: AppTextStyles.sectionTitle.copyWith(fontSize: 16),
              ),
              const Spacer(),
              InkWell(
                onTap: () => setState(() => _showChallenges = false),
                borderRadius: BorderRadius.circular(AppRadii.lg),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.keyboard_arrow_up_rounded,
                    size: 18,
                    color: Colors.white70,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xxs),
              if (_challengeLoading)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                )
              else
                InkWell(
                  onTap: () => _loadChallenges(showLoading: false),
                  borderRadius: BorderRadius.circular(AppRadii.lg),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      Icons.refresh_rounded,
                      size: 16,
                      color: Colors.white70,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ..._buildChallengeCadenceSections(),
        ],
      ),
    );
  }

  List<Widget> _buildChallengeCadenceSections() {
    final widgets = <Widget>[];
    for (final cadence in _challengeCadenceOrder) {
      final items = _challenges
          .where((challenge) => challenge.cadence.toUpperCase() == cadence)
          .toList(growable: false);
      if (items.isEmpty) continue;
      if (widgets.isNotEmpty) {
        widgets.add(const SizedBox(height: AppSpacing.md));
      }
      widgets.add(_buildChallengeCadenceHeader(cadence, items.length));
      widgets.add(const SizedBox(height: AppSpacing.xs));
      for (var i = 0; i < items.length; i++) {
        widgets.add(_buildChallengeItemCard(items[i]));
        if (i != items.length - 1) {
          widgets.add(const SizedBox(height: AppSpacing.sm));
        }
      }
    }
    return widgets;
  }

  Widget _buildChallengeCadenceHeader(String cadence, int count) {
    String title;
    String subtitle;
    switch (cadence) {
      case 'DAILY':
        title = 'Daily rhythm';
        subtitle = 'Quick check-ins and repeat participation every day.';
        break;
      case 'MONTHLY':
        title = 'Monthly focus';
        subtitle = 'Longer challenge arcs for milestones, recaps, and rewards.';
        break;
      default:
        title = 'Weekly momentum';
        subtitle = 'Shared goals, check-ins, and coach tips through the week.';
        break;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(title, style: AppTextStyles.bodyStrong.copyWith(fontSize: 15)),
            const SizedBox(width: AppSpacing.xs),
            Text(
              '$count',
              style: AppTextStyles.caption.copyWith(
                color: Colors.white70,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          subtitle,
          style: AppTextStyles.caption.copyWith(color: Colors.white60),
        ),
      ],
    );
  }

  Widget _buildChallengeItemCard(ChallengeSummary challenge) {
    final joining = _joiningChallengeIds.contains(challenge.id);
    final checkingIn = _checkinChallengeIds.contains(challenge.id);
    final loadingProgress = _progressChallengeIds.contains(challenge.id);
    final loadingLeaderboard = _leaderboardChallengeIds.contains(challenge.id);
    final cachedProgress = _challengeProgressById[challenge.id];
    final isLoadingProgress = _loadingChallengeProgressIds.contains(
      challenge.id,
    );

    // Dynamic goal target from rewards features if available
    int targetValue = 7; // sensible default
    if (challenge.rewards.isNotEmpty) {
      final firstReward = challenge.rewards.first;
      if (firstReward.progressTarget > 0) {
        targetValue = firstReward.progressTarget;
      } else if (firstReward.triggerThreshold != null) {
        targetValue = firstReward.triggerThreshold!;
      }
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.scaffold.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.65)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  challenge.title,
                  style: AppTextStyles.bodyStrong.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              _buildChallengeCadenceChip(challenge.cadenceLabel),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '${challenge.kind.replaceAll('_', ' ')} • ${challenge.participantCount} participants',
            style: AppTextStyles.caption.copyWith(color: Colors.white70),
          ),
          if ((challenge.description ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              challenge.description!,
              style: AppTextStyles.caption.copyWith(
                color: Colors.white60,
                height: 1.3,
              ),
            ),
          ],
          if (challenge.joined && cachedProgress != null) ...[
            const SizedBox(height: AppSpacing.sm),
            _buildChallengeProgressVisualizer(cachedProgress, targetValue),
          ] else if (challenge.joined && isLoadingProgress) ...[
            const SizedBox(height: AppSpacing.sm),
            const SizedBox(
              height: 4,
              child: LinearProgressIndicator(
                backgroundColor: Colors.white10,
                color: AppColors.primary,
              ),
            ),
          ],
          if (_challengeRewardPreviewLabel(challenge) != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                const Icon(
                  Icons.stars_rounded,
                  size: 14,
                  color: AppColors.primaryAccent,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Rewards: ${_challengeRewardPreviewLabel(challenge)!}',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.primaryAccent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xxs,
            children: [
              TextButton(
                onPressed: joining || checkingIn
                    ? null
                    : () => challenge.joined
                          ? _checkinChallenge(challenge)
                          : _joinChallenge(challenge),
                style: TextButton.styleFrom(
                  backgroundColor:
                      challenge.joined &&
                          cachedProgress?.hasCheckedInToday == true
                      ? Colors.green.withValues(alpha: 0.16)
                      : AppColors.primary,
                  foregroundColor:
                      challenge.joined &&
                          cachedProgress?.hasCheckedInToday == true
                      ? Colors.green
                      : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.lg),
                    side:
                        challenge.joined &&
                            cachedProgress?.hasCheckedInToday == true
                        ? const BorderSide(color: Colors.green, width: 1)
                        : BorderSide.none,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xxs,
                  ),
                ),
                child: Text(
                  challenge.joined
                      ? (checkingIn
                            ? 'Checking in...'
                            : (cachedProgress?.hasCheckedInToday == true
                                  ? '✓ Done today'
                                  : 'Check in'))
                      : (joining ? 'Joining...' : 'Join'),
                ),
              ),
              OutlinedButton(
                onPressed: loadingProgress
                    ? null
                    : () => _openChallengeDetail(challenge),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                  side: BorderSide(
                    color: AppColors.border.withValues(alpha: 0.65),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.lg),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xxs,
                  ),
                ),
                child: Text(loadingProgress ? 'Loading...' : 'Details'),
              ),
              OutlinedButton(
                onPressed: loadingLeaderboard
                    ? null
                    : () => _showChallengeLeaderboard(challenge),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                  side: BorderSide(
                    color: AppColors.border.withValues(alpha: 0.65),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.lg),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xxs,
                  ),
                ),
                child: Text(loadingLeaderboard ? 'Loading...' : 'Leaderboard'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChallengeProgressVisualizer(
    ChallengeProgress progress,
    int targetValue,
  ) {
    final double percent = targetValue > 0
        ? (progress.checkinDays / targetValue).clamp(0.0, 1.0)
        : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'My Progress: ${progress.checkinDays} / $targetValue days (${progress.totalValue} pts)',
                style: AppTextStyles.caption.copyWith(
                  color: Colors.white70,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (progress.hasCheckedInToday)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: 1,
                ),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(
                    color: Colors.green.withValues(alpha: 0.5),
                  ),
                ),
                child: Text(
                  'Streak: ${progress.checkinDays}d',
                  style: AppTextStyles.caption.copyWith(
                    color: Colors.green,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.pill),
          child: SizedBox(
            height: 6,
            child: LinearProgressIndicator(
              value: percent,
              backgroundColor: AppColors.inputBackground,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.primary,
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        _buildContributionStreak(progress.recentCheckins),
      ],
    );
  }

  Widget _buildContributionStreak(List<ChallengeRecentCheckin> checkins) {
    final recentCount = 7;
    final displayDots = List<bool>.filled(recentCount, false);

    // Map recent 7 days (today back to 6 days ago) to bool flags
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);

    for (final checkin in checkins) {
      if (checkin.checkinDate != null) {
        final cDate = checkin.checkinDate!.toLocal();
        final diffDays = todayDate
            .difference(DateTime(cDate.year, cDate.month, cDate.day))
            .inDays;
        if (diffDays >= 0 && diffDays < recentCount) {
          displayDots[recentCount - 1 - diffDays] = true;
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Last 7 days rhythm',
          style: AppTextStyles.caption.copyWith(
            color: AppColors.textMuted,
            fontSize: 10,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: List.generate(recentCount, (index) {
            final isDone = displayDots[index];
            return Container(
              margin: const EdgeInsets.only(right: 6),
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: isDone ? Colors.green : AppColors.inputBackground,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isDone
                      ? Colors.green
                      : AppColors.border.withValues(alpha: 0.5),
                  width: 1,
                ),
              ),
              child: isDone
                  ? const Center(
                      child: Icon(Icons.check, size: 8, color: Colors.white),
                    )
                  : null,
            );
          }),
        ),
      ],
    );
  }

  Widget _buildChallengeCard(ForumItem challengeForum) {
    final linkedChallenge = _challenges.cast<ChallengeSummary?>().firstWhere(
      (challenge) => challenge?.discussionForumId == challengeForum.id,
      orElse: () => null,
    );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.xl),
        onTap: () => _selectForum(challengeForum),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.xl),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF3C0D15), Color(0xFF1B1114)],
            ),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.55),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.emoji_events_outlined,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        linkedChallenge == null
                            ? 'Challenge discussion'
                            : '${linkedChallenge.cadenceLabel} challenge',
                        style: AppTextStyles.sectionTitle.copyWith(
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        linkedChallenge == null
                            ? 'Open ${challengeForum.name} for challenge check-ins and tips.'
                            : 'Open ${challengeForum.name} for ${linkedChallenge.title}.',
                        style: AppTextStyles.caption.copyWith(
                          color: Colors.white.withValues(alpha: 0.72),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                const Icon(Icons.chevron_right_rounded, color: Colors.white70),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChallengeCadenceChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  String? _challengeRewardPreviewLabel(ChallengeSummary challenge) {
    if (challenge.rewards.isNotEmpty) {
      final labels = challenge.rewards
          .take(2)
          .map((reward) => reward.rewardLabel)
          .where((label) => label.trim().isNotEmpty)
          .toList(growable: false);
      if (labels.isEmpty) return null;
      if (challenge.rewards.length > 2) {
        return '${labels.join(' • ')} +${challenge.rewards.length - 2} more';
      }
      return labels.join(' • ');
    }

    final fallback = (challenge.rewardTitle ?? '').trim();
    if (fallback.isEmpty) return null;
    return fallback;
  }

  Widget _buildNearbyTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: _CommunityScreenState._radiusOptions
                    .map(
                      (radius) => ChoiceChip(
                        label: Text(_radiusLabel(radius)),
                        selected: _nearbyRadiusMeters == radius,
                        onSelected: (_) {
                          setState(() => _nearbyRadiusMeters = radius);
                          _loadNearby(reset: true, showLoading: true);
                        },
                        selectedColor: AppColors.primary.withValues(
                          alpha: 0.24,
                        ),
                        backgroundColor: AppColors.surface,
                        side: BorderSide(
                          color: _nearbyRadiusMeters == radius
                              ? AppColors.primary.withValues(alpha: 0.9)
                              : AppColors.border.withValues(alpha: 0.65),
                        ),
                        labelStyle: AppTextStyles.caption.copyWith(
                          color: _nearbyRadiusMeters == radius
                              ? AppColors.primary
                              : Colors.white70,
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
              const SizedBox(height: AppSpacing.xs),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadii.lg),
                  border: Border.all(
                    color: AppColors.border.withValues(alpha: 0.65),
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String?>(
                    value: _nearbyRoleFilter,
                    isExpanded: true,
                    dropdownColor: AppColors.surface,
                    iconEnabledColor: Colors.white70,
                    style: AppTextStyles.body.copyWith(color: Colors.white),
                    items: _CommunityScreenState._roleOptions
                        .map(
                          (role) => DropdownMenuItem<String?>(
                            value: role,
                            child: Text(
                              role ?? 'All roles',
                              style: AppTextStyles.body.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: (nextRole) {
                      setState(() => _nearbyRoleFilter = nextRole);
                      _loadNearby(reset: true, showLoading: true);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(child: _buildNearbyBody()),
      ],
    );
  }

  String _radiusLabel(int radiusMeters) {
    final km = radiusMeters / 1000;
    if (km == km.roundToDouble()) {
      return '${km.toInt()} km';
    }
    return '${km.toStringAsFixed(1)} km';
  }

  Widget _buildNearbyBody() {
    if (_nearbyLoading && _nearbyUsers.isEmpty) {
      return const AppLoadingState(label: 'Finding nearby users...');
    }

    if (_nearbyError != null && _nearbyUsers.isEmpty) {
      return _StateMessage(
        message: _nearbyError!,
        actionLabel: 'Retry',
        onAction: () => _loadNearby(reset: true, showLoading: true),
        isError: true,
      );
    }

    if (_nearbyUsers.isEmpty) {
      return RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: AppColors.surface,
        onRefresh: () => _loadNearby(reset: true, showLoading: false),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          children: const [
            SizedBox(height: 120),
            _StateMessage(
              icon: Icons.location_off_rounded,
              message: 'No nearby users found with current filters.',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.surface,
      onRefresh: () => _loadNearby(reset: true, showLoading: false),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
        ),
        itemCount: _nearbyUsers.length + 1,
        separatorBuilder: (context, index) =>
            const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, index) {
          if (index == _nearbyUsers.length) {
            if (_nearbyLoadingMore) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Center(
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                ),
              );
            }
            if (_nearbyHasMore) {
              return Center(
                child: TextButton(
                  onPressed: () =>
                      _loadNearby(reset: false, showLoading: false),
                  child: const Text('Load more'),
                ),
              );
            }
            return const SizedBox(height: AppSpacing.s40);
          }

          final user = _nearbyUsers[index];
          final status = _effectiveNearbyStatus(user);
          return NearbyUserTile(
            user: user,
            status: status,
            isSendingRequest: _pendingConnectUserIds.contains(user.id),
            isCancellingRequest: _cancellingUserIds.contains(user.id),
            isDisconnecting: _disconnectingUserIds.contains(user.id),
            connectLabel: _nearbyConnectLabel(user, status: status),
            onConnect: () => _handleNearbyConnectTap(user),
            onCooldownInfoTap:
                _shouldExplainConnectionCooldown(user, status: status)
                ? () => _showConnectionCooldownMessageForUser(user)
                : null,
            onCancel: () => _cancelConnectionRequest(user),
            onDisconnect: () => _confirmDisconnect(user.id, user.displayName),
          );
        },
      ),
    );
  }

  Widget _buildRequestsTab() {
    if (_requestsLoading && _pendingRequests.isEmpty) {
      return const AppLoadingState(label: 'Loading requests...');
    }

    if (_requestsError != null && _pendingRequests.isEmpty) {
      return _StateMessage(
        message: _requestsError!,
        actionLabel: 'Retry',
        onAction: () => _loadPendingRequests(showLoading: true),
        isError: true,
      );
    }

    if (_pendingRequests.isEmpty) {
      return RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: AppColors.surface,
        onRefresh: () => _loadPendingRequests(showLoading: false),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          children: const [
            SizedBox(height: 120),
            _StateMessage(
              icon: Icons.person_add_disabled_rounded,
              message: 'No pending connection requests.',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.surface,
      onRefresh: () => _loadPendingRequests(showLoading: false),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.xs,
          AppSpacing.md,
          AppSpacing.md,
        ),
        itemCount: _pendingRequests.length,
        separatorBuilder: (context, index) =>
            const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, index) {
          final request = _pendingRequests[index];
          return PendingRequestTile(
            request: request,
            isProcessing: _processingRequestUserIds.contains(request.userId),
            onAccept: () =>
                _handleRequestAction(request: request, accept: true),
            onReject: () =>
                _handleRequestAction(request: request, accept: false),
          );
        },
      ),
    );
  }

  Widget _buildChatsTab() {
    if (_chatsLoading && _connections.isEmpty) {
      return const AppLoadingState(label: 'Loading chats...');
    }

    if (_chatsError != null && _connections.isEmpty) {
      return _StateMessage(
        message: _chatsError!,
        actionLabel: 'Retry',
        onAction: () => _loadConnections(showLoading: true),
        isError: true,
      );
    }

    if (_connections.isEmpty) {
      return RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: AppColors.surface,
        onRefresh: () => _loadConnections(showLoading: false),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          children: const [
            SizedBox(height: 120),
            _StateMessage(
              icon: Icons.forum_outlined,
              message:
                  'No connections yet.\nConnect with nearby users to start chatting.',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.surface,
      onRefresh: () => _loadConnections(showLoading: false),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.xs,
          AppSpacing.md,
          AppSpacing.md,
        ),
        itemCount: _connections.length,
        separatorBuilder: (context, index) =>
            const Divider(color: AppColors.border, height: 1, thickness: 0.5),
        itemBuilder: (context, index) {
          final conn = _connections[index];
          return _ConnectionChatTile(
            connection: conn,
            onTap: () => _openChat(conn),
            onLongPress: () =>
                _confirmDisconnect(conn.userId, conn.displayName),
          );
        },
      ),
    );
  }
}
