// ignore_for_file: invalid_use_of_protected_member

part of 'community_screen.dart';

extension _CommunityScreenController on _CommunityScreenState {
  Future<void> _loadForums({bool showLoading = true}) async {
    // SWR: if we have valid cached data and the screen is currently blank,
    // render it immediately so the user never sees a bare loading spinner
    // on revisit or first open when cache is warm.
    if (_forums.isEmpty) {
      final cached = ApiService.cachedForumList;
      if (cached != null) {
        final selected = _resolveSelectedForum(cached.items);
        setState(() {
          _forumLoading = false;
          _forumError = null;
          _forums = cached.items;
          _selectedForum = selected;
          _challengeForum = _findChallengeForum(
            forums: cached.items,
            challenges: _challenges,
          );
        });
        // Also restore cached posts for the selected forum.
        if (selected != null && _posts.isEmpty) {
          final cachedPosts = ApiService.cachedForumPosts(selected.id);
          if (cachedPosts != null) {
            setState(() {
              _posts = cachedPosts.items;
              _postsPage = cachedPosts.page;
              _postsHasMore = cachedPosts.hasNext;
              _postsLoading = false;
              _postsError = null;
            });
          }
        }
        // Downgrade to a silent background refresh; no loading spinner needed.
        showLoading = false;
      }
    }

    if (showLoading) {
      setState(() {
        _forumLoading = true;
        _forumError = null;
      });
    } else {
      setState(() {
        _forumError = null;
      });
    }

    try {
      final forumsPage = await ApiService.listForums(page: 1, pageSize: 20);
      final forums = forumsPage.items;
      if (!mounted) return;

      final selected = _resolveSelectedForum(forums);
      setState(() {
        _forumLoading = false;
        _forumError = null;
        _forums = forums;
        _selectedForum = selected;
        _challengeForum = _findChallengeForum(
          forums: forums,
          challenges: _challenges,
        );
      });

      if (selected != null) {
        await _loadForumPosts(
          forumId: selected.id,
          reset: true,
          showLoading: _posts.isEmpty, // skip spinner if posts already visible
        );
      } else {
        setState(() {
          _posts = const [];
          _postsHasMore = false;
          _postsLoading = false;
        });
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _forumLoading = false;
        _forumError = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _forumLoading = false;
        _forumError = 'Unable to load forums right now.';
      });
    }
  }

  ForumItem? _resolveSelectedForum(List<ForumItem> forums) {
    if (forums.isEmpty) return null;
    final current = _selectedForum;
    if (current == null) return forums.first;
    for (final forum in forums) {
      if (forum.id == current.id) return forum;
    }
    return forums.first;
  }

  ForumItem? _findChallengeForum({
    required List<ForumItem> forums,
    required List<ChallengeSummary> challenges,
  }) {
    final linkedForumIds = challenges
        .map((challenge) => challenge.discussionForumId)
        .whereType<int>()
        .toSet();
    for (final forum in forums) {
      if (linkedForumIds.contains(forum.id)) return forum;
    }
    for (final forum in forums) {
      if (forum.isChallengeForum) return forum;
    }
    return null;
  }

  Future<void> _loadChallenges({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _challengeLoading = true;
        _challengeError = null;
      });
    } else {
      setState(() {
        _challengeError = null;
      });
    }

    try {
      final page = await ApiService.listChallenges(page: 1, pageSize: 20);
      if (!mounted) return;
      setState(() {
        _challenges = page.items;
        _challengeLoading = false;
        _challengeError = null;
        _challengeForum = _findChallengeForum(
          forums: _forums,
          challenges: page.items,
        );
      });
      unawaited(_loadJoinedChallengeProgress(page.items));
      unawaited(_consumeChallengeNotificationRequest());
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _challengeLoading = false;
        _challengeError = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _challengeLoading = false;
        _challengeError = 'Unable to load challenges right now.';
      });
    }
  }

  void _handleChallengeNotificationRequest() {
    unawaited(_consumeChallengeNotificationRequest());
  }

  Future<void> _consumeChallengeNotificationRequest() async {
    final request = CommunityScreen._challengeNotificationRequest.value;
    if (request == null || !mounted) return;

    if (_activeTab != _CommunityTab.forum) {
      setState(() => _activeTab = _CommunityTab.forum);
    }
    if (!_showChallenges) {
      setState(() => _showChallenges = true);
    }

    if (_challengeLoading) {
      return;
    }
    if (_challenges.isEmpty) {
      await _loadChallenges(showLoading: false);
      if (!mounted) return;
    }

    CommunityScreen._challengeNotificationRequest.value = null;

    final challenge = _challenges.cast<ChallengeSummary?>().firstWhere(
      (item) => item?.id == request.challengeId,
      orElse: () => null,
    );
    if (challenge == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Challenge is not available right now.')),
      );
      return;
    }

    final action = request.action.trim().toLowerCase();
    if (action == 'leaderboard') {
      await _showChallengeLeaderboard(challenge);
      return;
    }
    await _openChallengeDetail(challenge);
  }

  void _replaceChallengeItem(ChallengeSummary next) {
    _challenges = _challenges
        .map((item) => item.id == next.id ? next : item)
        .toList(growable: false);
  }

  Future<void> _loadJoinedChallengeProgress(
    List<ChallengeSummary> challenges,
  ) async {
    for (final challenge in challenges) {
      if (challenge.joined) {
        unawaited(_loadChallengeProgress(challenge.id));
      }
    }
  }

  Future<void> _loadChallengeProgress(int challengeId) async {
    if (_loadingChallengeProgressIds.contains(challengeId)) return;
    setState(() => _loadingChallengeProgressIds.add(challengeId));
    try {
      final progress = await ApiService.getChallengeProgress(challengeId);
      if (!mounted) return;
      setState(() {
        _challengeProgressById[challengeId] = progress;
      });
    } catch (_) {
      // Progress cards are secondary; keep the main challenge list usable.
    } finally {
      if (mounted) {
        setState(() => _loadingChallengeProgressIds.remove(challengeId));
      }
    }
  }

  Future<void> _joinChallenge(ChallengeSummary challenge) async {
    if (_joiningChallengeIds.contains(challenge.id)) return;
    setState(() => _joiningChallengeIds.add(challenge.id));

    try {
      final result = await ApiService.joinChallenge(challenge.id);
      if (!mounted) return;
      setState(() {
        _replaceChallengeItem(
          challenge.copyWith(
            joined: result.joined,
            participantCount: result.participantCount,
          ),
        );
      });
      if (result.joined) {
        unawaited(_loadChallengeProgress(challenge.id));
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Challenge joined.')));
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to join challenge right now.')),
      );
    } finally {
      if (mounted) {
        setState(() => _joiningChallengeIds.remove(challenge.id));
      }
    }
  }

  Future<void> _checkinChallenge(ChallengeSummary challenge) async {
    if (_checkinChallengeIds.contains(challenge.id)) return;
    setState(() => _checkinChallengeIds.add(challenge.id));

    try {
      final result = await ApiService.checkinChallenge(
        challengeId: challenge.id,
      );
      if (!mounted) return;
      final rewardSuffix = result.grantedRewards.isEmpty
          ? ''
          : ' Rewards: ${result.grantedRewards.map((reward) => reward.title).join(', ')}.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Checked in. Streak days: ${result.streakDays}, Total: ${result.totalValue}.$rewardSuffix',
          ),
        ),
      );
      await _loadChallengeProgress(challenge.id);
      await _loadChallenges(showLoading: false);
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to check in right now.')),
      );
    } finally {
      if (mounted) {
        setState(() => _checkinChallengeIds.remove(challenge.id));
      }
    }
  }

  Future<void> _openChallengeDetail(ChallengeSummary challenge) async {
    if (_progressChallengeIds.contains(challenge.id)) return;
    setState(() => _progressChallengeIds.add(challenge.id));

    try {
      final result = await Navigator.of(context)
          .push<ChallengeDetailScreenResult>(
            softFadeSlideRoute(ChallengeDetailScreen(challenge: challenge)),
          );
      if (!mounted) return;
      await _loadChallenges(showLoading: false);
      if (result?.openDiscussionForumId != null) {
        await _openChallengeDiscussionForum(result!.openDiscussionForumId!);
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to load progress right now.')),
      );
    } finally {
      if (mounted) {
        setState(() => _progressChallengeIds.remove(challenge.id));
      }
    }
  }

  Future<void> _openChallengeDiscussionForum(int forumId) async {
    ForumItem? forum;
    for (final item in _forums) {
      if (item.id == forumId) {
        forum = item;
        break;
      }
    }
    if (forum == null) {
      await _loadForums(showLoading: false);
      if (!mounted) return;
      for (final item in _forums) {
        if (item.id == forumId) {
          forum = item;
          break;
        }
      }
    }
    if (forum == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Discussion thread is not available right now.'),
        ),
      );
      return;
    }
    if (_activeTab != _CommunityTab.forum) {
      setState(() => _activeTab = _CommunityTab.forum);
    }
    await _selectForum(forum);
  }

  Future<void> _showChallengeLeaderboard(ChallengeSummary challenge) async {
    if (_leaderboardChallengeIds.contains(challenge.id)) return;
    setState(() => _leaderboardChallengeIds.add(challenge.id));

    try {
      final page = await ApiService.getChallengeLeaderboard(
        challengeId: challenge.id,
        page: 1,
        pageSize: 20,
      );
      if (!mounted) return;

      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: Colors.transparent,
        isScrollControlled: true,
        builder: (context) {
          return _ChallengeLeaderboardSheet(
            challenge: challenge,
            entries: page.items,
          );
        },
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to load leaderboard right now.')),
      );
    } finally {
      if (mounted) {
        setState(() => _leaderboardChallengeIds.remove(challenge.id));
      }
    }
  }

  Future<void> _loadForumPosts({
    required int forumId,
    required bool reset,
    bool showLoading = false,
  }) async {
    if (reset) {
      // SWR: show cached posts immediately so the forum switch feels instant.
      final cached = ApiService.cachedForumPosts(forumId);
      if (cached != null && _selectedForum?.id == forumId) {
        setState(() {
          _posts = cached.items;
          _postsPage = cached.page;
          _postsHasMore = cached.hasNext;
          _postsLoading = false;
          _postsError = null;
        });
        showLoading = false; // Background refresh only
      } else {
        setState(() {
          _postsPage = 1;
          _postsHasMore = true;
          _postsError = null;
          if (showLoading) _postsLoading = true;
        });
      }
    } else {
      if (_postsLoadingMore || !_postsHasMore) return;
      setState(() {
        _postsLoadingMore = true;
        _postsError = null;
      });
    }

    final page = reset ? 1 : (_postsPage + 1);
    try {
      final postPage = await ApiService.listForumPosts(
        forumId: forumId,
        page: page,
        pageSize: 20,
      );
      if (!mounted || _selectedForum?.id != forumId) return;
      final nextPosts = postPage.items;

      setState(() {
        if (reset) {
          _posts = nextPosts;
        } else {
          _posts = [..._posts, ...nextPosts];
        }
        _postsPage = postPage.page;
        _postsHasMore = postPage.hasNext;
        _postsLoading = false;
        _postsLoadingMore = false;
        _postsError = null;
      });
    } on ApiException catch (error) {
      if (!mounted || _selectedForum?.id != forumId) return;
      setState(() {
        _postsLoading = false;
        _postsLoadingMore = false;
        _postsError = error.message;
      });
    } catch (_) {
      if (!mounted || _selectedForum?.id != forumId) return;
      setState(() {
        _postsLoading = false;
        _postsLoadingMore = false;
        _postsError = 'Unable to load forum posts right now.';
      });
    }
  }

  Future<void> _selectForum(ForumItem forum) async {
    if (_selectedForum?.id == forum.id) return;
    // Check cache before clearing the post list — avoids a blank-then-refill.
    final cached = ApiService.cachedForumPosts(forum.id);
    setState(() {
      _selectedForum = forum;
      _postsError = null;
      if (cached != null) {
        _posts = cached.items;
        _postsPage = cached.page;
        _postsHasMore = cached.hasNext;
        _postsLoading = false;
      } else {
        _posts = const [];
        _postsPage = 1;
        _postsHasMore = true;
      }
    });
    await _loadForumPosts(
      forumId: forum.id,
      reset: true,
      showLoading: cached == null,
    );
  }

  Future<void> _openCreatePostSheet() async {
    final forum = _selectedForum;
    if (forum == null) return;

    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _CreatePostSheet(
          forumName: forum.name,
          onSubmit: (title, content, images) => ApiService.createForumPost(
            forumId: forum.id,
            title: title,
            content: content,
            images: images,
          ),
        );
      },
    );

    if (created != true || !mounted) return;
    await _loadForumPosts(forumId: forum.id, reset: true, showLoading: true);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Post created.')));
  }

  void _openUserProfile(int userId) {
    Navigator.push(
      context,
      softFadeSlideRoute(PublicUserProfileScreen(userId: userId)),
    );
  }

  Future<void> _openCompactUserProfile(int userId) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _CompactPublicProfileSheet(
          userId: userId,
          onViewFullProfile: () => _openUserProfile(userId),
        );
      },
    );
  }

  Future<void> _openComments(ForumPostItem post) async {
    final didCreateComment = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _PostCommentsSheet(
          post: post,
          onAuthorTap: _openCompactUserProfile,
        );
      },
    );

    if (didCreateComment != true || !mounted) return;
    setState(() {
      _posts = _posts
          .map(
            (item) => item.id == post.id
                ? item.copyWith(commentCount: item.commentCount + 1)
                : item,
          )
          .toList(growable: false);
    });
  }

  Future<void> _togglePostReaction(
    ForumPostItem post,
    CommunityReaction reaction,
  ) async {
    if (_reactingPostIds.contains(post.id)) return;
    setState(() => _reactingPostIds.add(post.id));

    try {
      final state = post.userReaction == reaction
          ? await ApiService.unreactPost(post.id)
          : await ApiService.reactPost(postId: post.id, reaction: reaction);
      if (!mounted) return;
      setState(() {
        _posts = _posts
            .map(
              (item) => item.id == post.id
                  ? item.copyWith(
                      likeCount: state.likeCount,
                      dislikeCount: state.dislikeCount,
                      userReaction: state.userReaction,
                      clearUserReaction: state.userReaction == null,
                    )
                  : item,
            )
            .toList(growable: false);
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to update reaction right now.')),
      );
    } finally {
      if (mounted) {
        setState(() => _reactingPostIds.remove(post.id));
      }
    }
  }

  void _activateTab(_CommunityTab tab) {
    if (_activeTab == tab) return;

    // Stop polling timers when leaving those tabs.
    if (_activeTab == _CommunityTab.requests) {
      _stopRequestsPolling();
    }
    if (_activeTab == _CommunityTab.chats) {
      _stopChatsPolling();
    }

    setState(() => _activeTab = tab);

    if (tab == _CommunityTab.nearby) {
      final firstVisit = !_nearbyInitialized;
      _nearbyInitialized = true;
      // Always bg-refresh on every visit; show spinner only on first visit.
      _loadNearby(reset: true, showLoading: firstVisit);
    }
    if (tab == _CommunityTab.requests) {
      // Always reload on every visit, not just the first time.
      _loadPendingRequests(showLoading: !_requestsInitialized);
      _requestsInitialized = true;
      _startRequestsPolling();
    }
    if (tab == _CommunityTab.chats) {
      final firstVisit = !_chatsInitialized;
      _chatsInitialized = true;
      // Always bg-refresh on every visit; show spinner only on first visit.
      _loadConnections(showLoading: firstVisit);
      _startChatsPolling();
    }
  }

  void _startRequestsPolling() {
    _requestsPollingTimer?.cancel();
    _requestsPollingTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || _activeTab != _CommunityTab.requests) return;
      if (_requestsLoading) return;
      _loadPendingRequests(showLoading: false);
    });
  }

  void _stopRequestsPolling() {
    _requestsPollingTimer?.cancel();
    _requestsPollingTimer = null;
  }

  void _startChatsPolling() {
    _chatsPollingTimer?.cancel();
    _chatsPollingTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted || _activeTab != _CommunityTab.chats) return;
      if (_chatsLoading) return;
      _loadConnections(showLoading: false);
    });
  }

  void _stopChatsPolling() {
    _chatsPollingTimer?.cancel();
    _chatsPollingTimer = null;
  }

  Future<void> _loadConnections({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _chatsLoading = true;
        _chatsError = null;
      });
    } else {
      setState(() => _chatsError = null);
    }

    try {
      // Fire both requests in parallel.
      final connectionsFuture = ApiService.listActiveConnections();
      final conversationsFuture = ApiService.listChatConversations();

      final connections = await connectionsFuture;
      if (!mounted) return;

      // Attempt to enrich with conversation metadata (best-effort).
      List<ActiveConnection> enriched;
      try {
        final conversations = await conversationsFuture;
        final byUserId = {for (final c in conversations) c.otherUserId: c};
        enriched = connections
            .map((c) {
              final conv = byUserId[c.userId];
              return conv != null ? c.withConversation(conv) : c;
            })
            .toList(growable: false);
      } catch (_) {
        enriched = connections;
      }

      // Sort: most recent message first, then alphabetically.
      enriched.sort((a, b) {
        final ta = a.lastMessageAt;
        final tb = b.lastMessageAt;
        if (ta != null && tb != null) return tb.compareTo(ta);
        if (ta != null) return -1;
        if (tb != null) return 1;
        return a.displayName.compareTo(b.displayName);
      });

      if (!mounted) return;
      setState(() {
        _chatsLoading = false;
        _chatsError = null;
        _connections = enriched;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _chatsLoading = false;
        _chatsError = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _chatsLoading = false;
        _chatsError = 'Unable to load connections right now.';
      });
    }
  }

  void _openChat(ActiveConnection connection) {
    Navigator.of(context)
        .push<void>(
          MaterialPageRoute(
            builder: (_) => ChatScreen(
              otherUserId: connection.userId,
              otherUserName: connection.displayName,
              otherUserProfilePicture: connection.profilePictureUrl,
              otherUserRole: connection.role,
              conversationId: connection.conversationId,
            ),
          ),
        )
        .then((_) {
          // Refresh connection list after returning from chat.
          if (mounted && _chatsInitialized) {
            _loadConnections(showLoading: false);
          }
        });
  }

  Future<void> _confirmDisconnect(int userId, String displayName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          'Disconnect',
          style: TextStyle(
            fontFamily: 'Barlow',
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Are you sure you want to disconnect from $displayName?',
          style: const TextStyle(fontFamily: 'Barlow', color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text(
              'Cancel',
              style: TextStyle(fontFamily: 'Barlow', color: Colors.white70),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Disconnect',
              style: TextStyle(fontFamily: 'Barlow', color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _doDisconnect(userId);
  }

  Future<void> _doDisconnect(int userId) async {
    if (_disconnectingUserIds.contains(userId)) return;

    // Optimistic: remove from connections list if present.
    final removedAt = _connections.indexWhere((c) => c.userId == userId);
    final removedConn = removedAt >= 0 ? _connections[removedAt] : null;

    setState(() {
      _disconnectingUserIds.add(userId);
      if (removedAt >= 0) {
        _connections = _connections
            .where((c) => c.userId != userId)
            .toList(growable: false);
      }
      // Optimistic nearby update: immediately flip status to none.
      _nearbyUsers = _nearbyUsers
          .map(
            (u) => u.id == userId
                ? u.copyWith(
                    connectionStatus: NearbyConnectionStatus.none,
                    canSendConnectionRequestRaw: true,
                    clearConnectionRequestRetryAfterAt: true,
                  )
                : u,
          )
          .toList(growable: false);
    });

    try {
      await ApiService.disconnectConnection(userId);
      if (!mounted) return;
      if (_nearbyInitialized) {
        unawaited(_loadNearby(reset: true, showLoading: false));
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      _revertDisconnect(userId, removedAt, removedConn);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      _revertDisconnect(userId, removedAt, removedConn);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to disconnect right now.')),
      );
    } finally {
      if (mounted) setState(() => _disconnectingUserIds.remove(userId));
    }
  }

  void _revertDisconnect(
    int userId,
    int removedAt,
    ActiveConnection? removedConn,
  ) {
    setState(() {
      if (removedConn != null) {
        final restored = List<ActiveConnection>.from(_connections);
        restored.insert(removedAt.clamp(0, restored.length), removedConn);
        _connections = List.unmodifiable(restored);
      }
      // Revert nearby status back to active.
      _nearbyUsers = _nearbyUsers
          .map(
            (u) => u.id == userId
                ? u.copyWith(
                    connectionStatus: NearbyConnectionStatus.active,
                    canSendConnectionRequestRaw: false,
                    clearConnectionRequestRetryAfterAt: true,
                  )
                : u,
          )
          .toList(growable: false);
    });
  }

  void _scheduleNearbyCooldownRefresh() {
    _nearbyCooldownTimer?.cancel();

    DateTime? earliestRetryAt;
    for (final user in _nearbyUsers) {
      final retryAt = user.connectionRequestRetryAfterAt;
      if (retryAt == null || !retryAt.isAfter(DateTime.now())) continue;
      if (earliestRetryAt == null || retryAt.isBefore(earliestRetryAt)) {
        earliestRetryAt = retryAt;
      }
    }

    if (earliestRetryAt == null) return;

    final delay = earliestRetryAt.difference(DateTime.now());
    if (delay <= Duration.zero) {
      if (_nearbyInitialized) {
        unawaited(_loadNearby(reset: true, showLoading: false));
      } else if (mounted) {
        setState(() {});
      }
      return;
    }

    _nearbyCooldownTimer = Timer(delay, () {
      if (!mounted) return;
      if (_nearbyInitialized) {
        unawaited(_loadNearby(reset: true, showLoading: false));
      } else {
        setState(() {});
      }
    });
  }

  Future<void> _loadNearby({
    required bool reset,
    bool showLoading = false,
  }) async {
    if (reset) {
      // Show stale cached data immediately while fresh data loads.
      if (_nearbyUsers.isEmpty) {
        final cacheKey = ApiService.nearbyUsersCacheKey(
          radiusMeters: _nearbyRadiusMeters,
          role: _nearbyRoleFilter,
        );
        final cached = ApiService.cachedNearby(cacheKey);
        if (cached != null) {
          setState(() {
            _nearbyUsers = cached.items;
            _nearbyPage = cached.page;
            _nearbyHasMore = cached.hasNext;
            _nearbyLoading = false;
            _nearbyError = null;
          });
          _scheduleNearbyCooldownRefresh();
          showLoading = false;
        }
      }
      if (showLoading) {
        setState(() {
          _nearbyLoading = true;
          _nearbyError = null;
          _nearbyPage = 1;
          _nearbyHasMore = true;
        });
      } else {
        setState(() {
          _nearbyError = null;
          _nearbyPage = 1;
          _nearbyHasMore = true;
        });
      }
    } else {
      if (_nearbyLoadingMore || !_nearbyHasMore) return;
      setState(() {
        _nearbyLoadingMore = true;
      });
    }

    final page = reset ? 1 : (_nearbyPage + 1);
    try {
      final nearbyPage = await ApiService.findNearbyUsers(
        radiusMeters: _nearbyRadiusMeters,
        role: _nearbyRoleFilter,
        page: page,
        pageSize: _CommunityScreenState._nearbyPageSize,
      );
      if (!mounted) return;
      final users = nearbyPage.items;

      setState(() {
        if (reset) {
          _nearbyUsers = users;
          _requestedUserIds.clear();
        } else {
          _nearbyUsers = [..._nearbyUsers, ...users];
        }
        _nearbyPage = nearbyPage.page;
        _nearbyHasMore = nearbyPage.hasNext;
        _nearbyLoading = false;
        _nearbyLoadingMore = false;
        _nearbyError = null;
      });
      _scheduleNearbyCooldownRefresh();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _nearbyLoading = false;
        _nearbyLoadingMore = false;
        _nearbyError = _nearbyErrorMessage(error);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _nearbyLoading = false;
        _nearbyLoadingMore = false;
        _nearbyError = 'Unable to load nearby users right now.';
      });
    }
  }

  String _nearbyErrorMessage(ApiException error) {
    if (error.errorCode == 'NEARBY_LOCATION_REQUIRED') {
      return 'Nearby requires your location. Update your location in profile settings and try again.';
    }
    return error.message;
  }

  bool _canInitiateConnectionRequest(
    NearbyUser user, {
    NearbyConnectionStatus? status,
  }) {
    final resolvedStatus = status ?? _effectiveNearbyStatus(user);
    if (resolvedStatus == NearbyConnectionStatus.pendingOutgoing ||
        resolvedStatus == NearbyConnectionStatus.pendingIncoming ||
        resolvedStatus == NearbyConnectionStatus.active) {
      return false;
    }
    return user.canSendConnectionRequest;
  }

  bool _shouldExplainConnectionCooldown(
    NearbyUser user, {
    NearbyConnectionStatus? status,
  }) {
    final resolvedStatus = status ?? _effectiveNearbyStatus(user);
    if (resolvedStatus == NearbyConnectionStatus.pendingOutgoing ||
        resolvedStatus == NearbyConnectionStatus.pendingIncoming ||
        resolvedStatus == NearbyConnectionStatus.active) {
      return false;
    }
    return !user.canSendConnectionRequest;
  }

  String _retryDelayText({DateTime? retryAt, int? retryAfterSeconds}) {
    var remaining = retryAt?.difference(DateTime.now());
    if ((remaining == null || remaining <= Duration.zero) &&
        retryAfterSeconds != null &&
        retryAfterSeconds > 0) {
      remaining = Duration(seconds: retryAfterSeconds);
    }

    if (remaining == null || remaining <= Duration.zero) {
      return 'later';
    }
    if (remaining.inMinutes < 1) {
      return 'in less than a minute';
    }
    if (remaining.inHours < 1) {
      final minutes = remaining.inMinutes;
      return 'in $minutes minute${minutes == 1 ? '' : 's'}';
    }
    if (remaining.inDays < 1) {
      final hours = remaining.inHours;
      return 'in $hours hour${hours == 1 ? '' : 's'}';
    }
    final days = remaining.inDays;
    return 'in $days day${days == 1 ? '' : 's'}';
  }

  String _connectionRetryMessageForUser(NearbyUser user) {
    final when = _retryDelayText(retryAt: user.connectionRequestRetryAfterAt);
    if (when == 'later') {
      return 'You can send another request later.';
    }
    return 'You can send another request $when.';
  }

  String _connectionRetryMessageForError(ApiException error) {
    final when = _retryDelayText(
      retryAt: error.retryAfterAt,
      retryAfterSeconds: error.retryAfterSeconds,
    );
    if (when == 'later') {
      return error.message.isNotEmpty
          ? error.message
          : 'You can send another request later.';
    }
    return 'You can send another request $when.';
  }

  void _showConnectionCooldownMessageForUser(NearbyUser user) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_connectionRetryMessageForUser(user))),
    );
  }

  Future<void> _handleNearbyConnectTap(NearbyUser user) async {
    final status = _effectiveNearbyStatus(user);
    if (_canInitiateConnectionRequest(user, status: status)) {
      await _sendFriendRequest(user);
      return;
    }
    if (_shouldExplainConnectionCooldown(user, status: status)) {
      _showConnectionCooldownMessageForUser(user);
    }
  }

  String _nearbyConnectLabel(
    NearbyUser user, {
    NearbyConnectionStatus? status,
  }) {
    final resolvedStatus = status ?? _effectiveNearbyStatus(user);
    if (resolvedStatus == NearbyConnectionStatus.rejected &&
        user.canSendConnectionRequest) {
      return 'Connect again';
    }
    if (_shouldExplainConnectionCooldown(user, status: resolvedStatus)) {
      return 'Try later';
    }
    return 'Connect';
  }

  Future<void> _sendFriendRequest(NearbyUser user) async {
    final status = _effectiveNearbyStatus(user);
    if (_pendingConnectUserIds.contains(user.id) ||
        !_canInitiateConnectionRequest(user, status: status)) {
      if (_shouldExplainConnectionCooldown(user, status: status)) {
        _showConnectionCooldownMessageForUser(user);
      }
      return;
    }

    // Optimistic: immediately treat as pendingOutgoing so the button flips
    // to "Cancel" without waiting for the API round-trip.
    setState(() {
      _pendingConnectUserIds.add(user.id);
      _requestedUserIds.add(user.id);
    });

    try {
      final result = await ApiService.sendConnectionRequest(
        targetId: user.id,
        connectionType: 'FRIEND',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message ?? 'Connection request sent.')),
      );
      await _loadNearby(reset: true, showLoading: false);
    } on ApiException catch (error) {
      if (!mounted) return;
      // Revert optimistic update on failure.
      setState(() => _requestedUserIds.remove(user.id));
      final message = error.errorCode == 'CONNECTION_REQUEST_REJECTED_COOLDOWN'
          ? _connectionRetryMessageForError(error)
          : error.message;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      if (error.errorCode == 'CONNECTION_REQUEST_REJECTED_COOLDOWN' &&
          _nearbyInitialized) {
        unawaited(_loadNearby(reset: true, showLoading: false));
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _requestedUserIds.remove(user.id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to send request right now.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _pendingConnectUserIds.remove(user.id);
        });
      }
    }
  }

  Future<void> _cancelConnectionRequest(NearbyUser user) async {
    if (_cancellingUserIds.contains(user.id)) return;
    if (_effectiveNearbyStatus(user) !=
        NearbyConnectionStatus.pendingOutgoing) {
      return;
    }

    setState(() => _cancellingUserIds.add(user.id));

    try {
      await ApiService.cancelConnectionRequest(user.id);
      if (!mounted) return;
      setState(() {
        _requestedUserIds.remove(user.id);
        // Revert the server-side status in the list so the tile immediately
        // shows "Connect" without waiting for a full reload.
        _nearbyUsers = _nearbyUsers
            .map(
              (u) => u.id == user.id
                  ? u.copyWith(
                      connectionStatus: NearbyConnectionStatus.none,
                      canSendConnectionRequestRaw: true,
                      clearConnectionRequestRetryAfterAt: true,
                    )
                  : u,
            )
            .toList(growable: false);
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to cancel request right now.')),
      );
    } finally {
      if (mounted) {
        setState(() => _cancellingUserIds.remove(user.id));
      }
    }
  }

  NearbyConnectionStatus _effectiveNearbyStatus(NearbyUser user) {
    if (_requestedUserIds.contains(user.id)) {
      return NearbyConnectionStatus.pendingOutgoing;
    }
    return user.connectionStatus;
  }

  Future<void> _loadPendingRequests({bool showLoading = false}) async {
    if (showLoading) {
      setState(() {
        _requestsLoading = true;
        _requestsError = null;
      });
    } else {
      setState(() {
        _requestsError = null;
      });
    }

    try {
      final requests = await ApiService.listPendingConnectionRequests();
      if (!mounted) return;
      setState(() {
        _pendingRequests = requests;
        _requestsLoading = false;
        _requestsError = null;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _requestsLoading = false;
        _requestsError = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _requestsLoading = false;
        _requestsError = 'Unable to load pending requests right now.';
      });
    }
  }

  Future<void> _handleRequestAction({
    required PendingConnectionRequest request,
    required bool accept,
  }) async {
    if (_processingRequestUserIds.contains(request.userId)) return;

    // Optimistic: remove from list immediately so the UI feels instant.
    final removedAt = _pendingRequests.indexOf(request);
    setState(() {
      _processingRequestUserIds.add(request.userId);
      _pendingRequests = _pendingRequests
          .where((r) => r.userId != request.userId)
          .toList(growable: false);
    });

    try {
      final result = accept
          ? await ApiService.acceptConnection(request.userId)
          : await ApiService.rejectConnection(request.userId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.message ??
                (accept ? 'Request accepted.' : 'Request rejected.'),
          ),
        ),
      );
      await _refreshConnectionRelatedState();
    } on ApiException catch (error) {
      if (!mounted) return;
      if (_isStaleRequestError(error)) {
        // Sender cancelled before we could respond — keep removed, reload.
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This request is no longer available.')),
        );
        await _loadPendingRequests(showLoading: false);
      } else {
        // Restore on real error so the user can retry.
        setState(() {
          final restored = List<PendingConnectionRequest>.from(
            _pendingRequests,
          );
          final insertIdx = removedAt.clamp(0, restored.length);
          restored.insert(insertIdx, request);
          _pendingRequests = restored;
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (!mounted) return;
      // Restore on unexpected error.
      setState(() {
        final restored = List<PendingConnectionRequest>.from(_pendingRequests);
        final insertIdx = removedAt.clamp(0, restored.length);
        restored.insert(insertIdx, request);
        _pendingRequests = restored;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            accept
                ? 'Unable to accept this request right now.'
                : 'Unable to reject this request right now.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _processingRequestUserIds.remove(request.userId);
        });
      }
    }
  }

  bool _isStaleRequestError(ApiException error) {
    if (error.statusCode == 404) return true;
    final code = error.errorCode?.toUpperCase() ?? '';
    return code == 'RESOURCE_NOT_FOUND' ||
        code == 'CONNECTION_REQUEST_NOT_FOUND' ||
        code == 'NOT_FOUND';
  }

  Future<void> _refreshConnectionRelatedState() async {
    await Future.wait([
      _loadPendingRequests(showLoading: false),
      if (_nearbyInitialized) _loadNearby(reset: true, showLoading: false),
    ]);
  }
}
