import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:simplicity_mobile/models/challenge.dart';
import 'package:simplicity_mobile/models/community.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:simplicity_mobile/widgets/app_network_image.dart';
import 'package:simplicity_mobile/widgets/community/forum_post_tile.dart';
import 'package:simplicity_mobile/widgets/community/nearby_user_tile.dart';
import 'package:simplicity_mobile/widgets/community/pending_request_tile.dart';

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

enum _CommunityTab { forum, nearby, requests }

class _CommunityScreenState extends State<CommunityScreen> {
  static const int _nearbyPageSize = 20;
  static const List<int> _radiusOptions = [5000, 10000, 25000, 50000];
  static const List<String?> _roleOptions = [
    null,
    'USER',
    'TRAINER',
    'NUTRITIONIST',
  ];

  _CommunityTab _activeTab = _CommunityTab.forum;

  bool _forumLoading = false;
  String? _forumError;
  List<ForumItem> _forums = const [];
  ForumItem? _selectedForum;
  ForumItem? _challengeForum;
  bool _challengeLoading = false;
  String? _challengeError;
  List<ChallengeSummary> _challenges = const [];
  bool _showChallenges = false;
  final Set<int> _joiningChallengeIds = <int>{};
  final Set<int> _checkinChallengeIds = <int>{};
  final Set<int> _progressChallengeIds = <int>{};
  final Set<int> _leaderboardChallengeIds = <int>{};
  List<ForumPostItem> _posts = const [];
  bool _postsLoading = false;
  bool _postsLoadingMore = false;
  bool _postsHasMore = true;
  int _postsPage = 1;
  String? _postsError;
  final Set<int> _reactingPostIds = <int>{};

  bool _nearbyInitialized = false;
  bool _nearbyLoading = false;
  bool _nearbyLoadingMore = false;
  String? _nearbyError;
  int _nearbyRadiusMeters = 10000;
  String? _nearbyRoleFilter;
  List<NearbyUser> _nearbyUsers = const [];
  final Set<int> _pendingConnectUserIds = <int>{};
  final Set<int> _requestedUserIds = <int>{};
  bool _nearbyHasMore = true;
  int _nearbyPage = 1;

  bool _requestsInitialized = false;
  bool _requestsLoading = false;
  String? _requestsError;
  List<PendingConnectionRequest> _pendingRequests = const [];
  final Set<int> _processingRequestUserIds = <int>{};

  @override
  void initState() {
    super.initState();
    _loadForums();
    _loadChallenges();
  }

  Future<void> _loadForums({bool showLoading = true}) async {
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
        _challengeForum = _findChallengeForum(forums);
      });

      if (selected != null) {
        await _loadForumPosts(
          forumId: selected.id,
          reset: true,
          showLoading: true,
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

  ForumItem? _findChallengeForum(List<ForumItem> forums) {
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
      });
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

  void _replaceChallengeItem(ChallengeSummary next) {
    _challenges = _challenges
        .map((item) => item.id == next.id ? next : item)
        .toList(growable: false);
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Checked in. Streak days: ${result.streakDays}, Total: ${result.totalValue}.',
          ),
        ),
      );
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

  Future<void> _showChallengeProgress(ChallengeSummary challenge) async {
    if (_progressChallengeIds.contains(challenge.id)) return;
    setState(() => _progressChallengeIds.add(challenge.id));

    try {
      final progress = await ApiService.getChallengeProgress(challenge.id);
      if (!mounted) return;

      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: Colors.transparent,
        isScrollControlled: true,
        builder: (context) {
          return _ChallengeProgressSheet(
            challenge: challenge,
            progress: progress,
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
        const SnackBar(content: Text('Unable to load progress right now.')),
      );
    } finally {
      if (mounted) {
        setState(() => _progressChallengeIds.remove(challenge.id));
      }
    }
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
      setState(() {
        _postsPage = 1;
        _postsHasMore = true;
        _postsError = null;
        if (showLoading) {
          _postsLoading = true;
        }
      });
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
    setState(() {
      _selectedForum = forum;
      _posts = const [];
      _postsPage = 1;
      _postsHasMore = true;
      _postsError = null;
    });
    await _loadForumPosts(forumId: forum.id, reset: true, showLoading: true);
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

  Future<void> _openComments(ForumPostItem post) async {
    final didCreateComment = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _PostCommentsSheet(post: post);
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
    setState(() => _activeTab = tab);

    if (tab == _CommunityTab.nearby && !_nearbyInitialized) {
      _nearbyInitialized = true;
      _loadNearby(reset: true, showLoading: true);
    }
    if (tab == _CommunityTab.requests && !_requestsInitialized) {
      _requestsInitialized = true;
      _loadPendingRequests(showLoading: true);
    }
  }

  Future<void> _loadNearby({
    required bool reset,
    bool showLoading = false,
  }) async {
    if (reset) {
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
        pageSize: _nearbyPageSize,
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

  Future<void> _sendFriendRequest(NearbyUser user) async {
    if (_pendingConnectUserIds.contains(user.id) ||
        _effectiveNearbyStatus(user) != NearbyConnectionStatus.none) {
      return;
    }

    setState(() {
      _pendingConnectUserIds.add(user.id);
    });

    try {
      final result = await ApiService.sendConnectionRequest(
        targetId: user.id,
        connectionType: 'FRIEND',
      );
      if (!mounted) return;
      setState(() {
        _requestedUserIds.add(user.id);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message ?? 'Connection request sent.')),
      );
      await _loadPendingRequests(showLoading: false);
      await _loadNearby(reset: true, showLoading: false);
      try {
        await ApiService.listConnections();
      } catch (_) {
        // Keep the UI responsive even if this sync call fails.
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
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

    setState(() {
      _processingRequestUserIds.add(request.userId);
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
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

  Future<void> _refreshConnectionRelatedState() async {
    await _loadPendingRequests(showLoading: false);
    if (_nearbyInitialized) {
      await _loadNearby(reset: true, showLoading: false);
    }
    try {
      await ApiService.listConnections();
    } catch (_) {
      // No-op: this refresh is optional for UI consistency.
    }
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.scaffold,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              0,
            ),
            child: _CommunityTabSelector(
              activeTab: _activeTab,
              onSelect: _activateTab,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: switch (_activeTab) {
                _CommunityTab.forum => _buildForumTab(),
                _CommunityTab.nearby => _buildNearbyTab(),
                _CommunityTab.requests => _buildRequestsTab(),
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildForumTab() {
    if (_forumLoading && _forums.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (_forumError != null && _forums.isEmpty) {
      return _StateMessage(
        message: _forumError!,
        actionLabel: 'Retry',
        onAction: () => _loadForums(showLoading: true),
      );
    }

    if (_forums.isEmpty) {
      return const _StateMessage(message: 'No forums available yet.');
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
            )
          else if (_posts.isEmpty)
            const _StateMessage(message: 'No posts yet. Create the first post.')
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
        child: const Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.primary,
            ),
          ),
        ),
      );
    }

    if (_challengeError != null && _challenges.isEmpty) {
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
              'Challenges',
              style: AppTextStyles.sectionTitle.copyWith(fontSize: 16),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              _challengeError!,
              style: AppTextStyles.caption.copyWith(color: Colors.white70),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextButton(
              onPressed: () => _loadChallenges(showLoading: true),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_challenges.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadii.xl),
          border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
        ),
        child: Text(
          'No active challenges right now.',
          style: AppTextStyles.caption.copyWith(color: Colors.white70),
        ),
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
          for (var i = 0; i < _challenges.length; i++) ...[
            _buildChallengeItemCard(_challenges[i]),
            if (i != _challenges.length - 1)
              const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ),
    );
  }

  Widget _buildChallengeItemCard(ChallengeSummary challenge) {
    final joining = _joiningChallengeIds.contains(challenge.id);
    final checkingIn = _checkinChallengeIds.contains(challenge.id);
    final loadingProgress = _progressChallengeIds.contains(challenge.id);
    final loadingLeaderboard = _leaderboardChallengeIds.contains(challenge.id);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.scaffold.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            challenge.title,
            style: AppTextStyles.bodyStrong.copyWith(fontSize: 14),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '${challenge.kind} • ${challenge.participantCount} participants',
            style: AppTextStyles.caption.copyWith(color: Colors.white70),
          ),
          if ((challenge.description ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xxs),
          ],
          const SizedBox(height: AppSpacing.xxs),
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
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.lg),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xxs,
                  ),
                ),
                child: Text(
                  challenge.joined
                      ? (checkingIn ? 'Checking in...' : 'Check in')
                      : (joining ? 'Joining...' : 'Join'),
                ),
              ),
              OutlinedButton(
                onPressed: loadingProgress
                    ? null
                    : () => _showChallengeProgress(challenge),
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
                child: Text(loadingProgress ? 'Loading...' : 'Progress'),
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

  Widget _buildChallengeCard(ForumItem challengeForum) {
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
                        'Weekly Challenge',
                        style: AppTextStyles.sectionTitle.copyWith(
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        'Join this week in ${challengeForum.name}.',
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
                children: _radiusOptions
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
                    items: _roleOptions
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
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (_nearbyError != null && _nearbyUsers.isEmpty) {
      return _StateMessage(
        message: _nearbyError!,
        actionLabel: 'Retry',
        onAction: () => _loadNearby(reset: true, showLoading: true),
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
            onConnect: () => _sendFriendRequest(user),
          );
        },
      ),
    );
  }

  Widget _buildRequestsTab() {
    if (_requestsLoading && _pendingRequests.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (_requestsError != null && _pendingRequests.isEmpty) {
      return _StateMessage(
        message: _requestsError!,
        actionLabel: 'Retry',
        onAction: () => _loadPendingRequests(showLoading: true),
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
            _StateMessage(message: 'No pending connection requests.'),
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
}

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
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: _TabChip(
              label: 'Nearby',
              selected: activeTab == _CommunityTab.nearby,
              onTap: () => onSelect(_CommunityTab.nearby),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: _TabChip(
              label: 'Requests',
              selected: activeTab == _CommunityTab.requests,
              onTap: () => onSelect(_CommunityTab.requests),
            ),
          ),
        ],
      ),
    );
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
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.s10,
          horizontal: AppSpacing.xs,
        ),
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

class _CreatePostSheet extends StatefulWidget {
  final String forumName;
  final Future<ForumPostItem?> Function(
    String title,
    String content,
    List<String> images,
  )
  onSubmit;

  const _CreatePostSheet({required this.forumName, required this.onSubmit});

  @override
  State<_CreatePostSheet> createState() => _CreatePostSheetState();
}

class _CreatePostSheetState extends State<_CreatePostSheet> {
  final ImagePicker _imagePicker = ImagePicker();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();
  List<XFile> _selectedImages = const [];
  bool _submitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    if (_submitting) return;
    try {
      final picked = await _imagePicker.pickMultiImage(
        imageQuality: 88,
        maxWidth: 1600,
      );
      if (!mounted || picked.isEmpty) return;
      setState(() {
        _selectedImages = [..._selectedImages, ...picked];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to open image picker right now.';
      });
    }
  }

  void _removeSelectedImage(XFile file) {
    if (_submitting) return;
    setState(() {
      _selectedImages = _selectedImages
          .where((item) => item.path != file.path)
          .toList(growable: false);
    });
  }

  Future<List<String>> _uploadPostImages() async {
    if (_selectedImages.isEmpty) return const [];

    final uploaded = <String>[];
    for (var i = 0; i < _selectedImages.length; i++) {
      final image = _selectedImages[i];
      final bytes = await image.readAsBytes();
      if (bytes.isEmpty) continue;

      final fallbackName =
          'community_post_${DateTime.now().millisecondsSinceEpoch}_$i.jpg';
      final filename = image.name.trim().isEmpty ? fallbackName : image.name;
      final fileType = ApiService.guessImageMimeType(filename);
      final upload = await ApiService.requestUploadUrl(
        filename: filename,
        fileType: fileType,
        uploadType: 'community_post',
      );
      await ApiService.uploadBinary(
        uploadUrl: upload.uploadUrl,
        bytes: bytes,
        fileType: fileType,
      );
      uploaded.add(upload.publicUrl);
    }
    return uploaded.toList(growable: false);
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();
    if (title.isEmpty || content.isEmpty) {
      setState(() {
        _errorMessage = 'Title and content are required.';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      final imageUrls = await _uploadPostImages();
      await widget.onSubmit(title, content, imageUrls);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = 'Unable to create post right now.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.sheetBackground,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.xxxl),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md + bottomInset,
      ),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'New Post',
              style: AppTextStyles.sectionTitle.copyWith(fontSize: 18),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'Forum: ${widget.forumName}',
              style: AppTextStyles.caption.copyWith(color: Colors.white70),
            ),
            const SizedBox(height: AppSpacing.md),
            _InputField(
              controller: _titleController,
              hintText: 'Title',
              minLines: 1,
              maxLines: 2,
            ),
            const SizedBox(height: AppSpacing.sm),
            _InputField(
              controller: _contentController,
              hintText: 'Write your post...',
              minLines: 4,
              maxLines: 7,
            ),
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _submitting ? null : _pickImages,
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.surface,
                  foregroundColor: Colors.white70,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.lg),
                  ),
                ),
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                label: Text(
                  _selectedImages.isEmpty
                      ? 'Attach images'
                      : '${_selectedImages.length} image(s) selected',
                ),
              ),
            ),
            if (_selectedImages.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: _selectedImages
                    .map(
                      (file) => Container(
                        constraints: const BoxConstraints(maxWidth: 220),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                          vertical: AppSpacing.xxs,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(AppRadii.lg),
                          border: Border.all(
                            color: AppColors.border.withValues(alpha: 0.65),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.image_outlined,
                              size: 14,
                              color: Colors.white70,
                            ),
                            const SizedBox(width: AppSpacing.xxs),
                            Flexible(
                              child: Text(
                                file.name,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.caption.copyWith(
                                  color: Colors.white70,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xxs),
                            GestureDetector(
                              onTap: () => _removeSelectedImage(file),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 14,
                                color: Colors.white54,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
            ],
            if (_errorMessage != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                _errorMessage!,
                style: AppTextStyles.caption.copyWith(color: AppColors.danger),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: _submitting ? null : _submit,
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.s10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.lg),
                  ),
                ),
                child: _submitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Create post',
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PostCommentsSheet extends StatefulWidget {
  final ForumPostItem post;

  const _PostCommentsSheet({required this.post});

  @override
  State<_PostCommentsSheet> createState() => _PostCommentsSheetState();
}

class _PostCommentsSheetState extends State<_PostCommentsSheet> {
  final ImagePicker _imagePicker = ImagePicker();
  final TextEditingController _commentController = TextEditingController();
  List<XFile> _selectedImages = const [];

  bool _loading = true;
  bool _loadingMore = false;
  bool _creating = false;
  bool _didCreateComment = false;
  String? _errorMessage;
  List<ForumCommentItem> _comments = const [];
  int _page = 1;
  bool _hasMore = true;
  final Set<int> _reactingCommentIds = <int>{};

  @override
  void initState() {
    super.initState();
    _loadComments(reset: true, showLoading: true);
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _pickCommentImages() async {
    if (_creating) return;
    try {
      final picked = await _imagePicker.pickMultiImage(
        imageQuality: 88,
        maxWidth: 1600,
      );
      if (!mounted || picked.isEmpty) return;
      setState(() {
        _selectedImages = [..._selectedImages, ...picked];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to open image picker right now.';
      });
    }
  }

  void _removeSelectedImage(XFile file) {
    if (_creating) return;
    setState(() {
      _selectedImages = _selectedImages
          .where((item) => item.path != file.path)
          .toList(growable: false);
    });
  }

  Future<List<String>> _uploadCommentImages() async {
    if (_selectedImages.isEmpty) return const [];
    final uploaded = <String>[];
    for (var i = 0; i < _selectedImages.length; i++) {
      final image = _selectedImages[i];
      final bytes = await image.readAsBytes();
      if (bytes.isEmpty) continue;
      final fallbackName =
          'community_comment_${DateTime.now().millisecondsSinceEpoch}_$i.jpg';
      final filename = image.name.trim().isEmpty ? fallbackName : image.name;
      final fileType = ApiService.guessImageMimeType(filename);
      final upload = await ApiService.requestUploadUrl(
        filename: filename,
        fileType: fileType,
        uploadType: 'community_comment',
      );
      await ApiService.uploadBinary(
        uploadUrl: upload.uploadUrl,
        bytes: bytes,
        fileType: fileType,
      );
      uploaded.add(upload.publicUrl);
    }
    return uploaded.toList(growable: false);
  }

  Future<void> _loadComments({
    required bool reset,
    bool showLoading = false,
  }) async {
    if (reset) {
      setState(() {
        _page = 1;
        _hasMore = true;
        _errorMessage = null;
        if (showLoading) {
          _loading = true;
        }
      });
    } else {
      if (_loadingMore || !_hasMore) return;
      setState(() {
        _loadingMore = true;
      });
    }

    final page = reset ? 1 : (_page + 1);
    try {
      final commentsPage = await ApiService.listPostComments(
        postId: widget.post.id,
        page: page,
        pageSize: 20,
      );
      final comments = commentsPage.items;
      if (!mounted) return;
      setState(() {
        if (reset) {
          _comments = comments;
        } else {
          _comments = [..._comments, ...comments];
        }
        _page = commentsPage.page;
        _hasMore = commentsPage.hasNext;
        _loading = false;
        _loadingMore = false;
        _errorMessage = null;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _errorMessage = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _errorMessage = 'Unable to load comments right now.';
      });
    }
  }

  Future<void> _sendComment() async {
    if (_creating) return;
    final content = _commentController.text.trim();
    if (content.isEmpty) return;

    setState(() {
      _creating = true;
      _errorMessage = null;
    });
    try {
      final imageUrls = await _uploadCommentImages();
      final comment = await ApiService.createPostComment(
        postId: widget.post.id,
        content: content,
        images: imageUrls,
      );
      if (!mounted) return;
      _commentController.clear();
      setState(() {
        _creating = false;
        _didCreateComment = true;
        _selectedImages = const [];
        if (comment != null) {
          _comments = [comment, ..._comments];
        }
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _creating = false;
        _errorMessage = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _creating = false;
        _errorMessage = 'Unable to post your comment right now.';
      });
    }
  }

  Future<void> _toggleCommentReaction(
    ForumCommentItem comment,
    CommunityReaction reaction,
  ) async {
    if (_reactingCommentIds.contains(comment.id)) return;
    setState(() => _reactingCommentIds.add(comment.id));
    try {
      final state = comment.userReaction == reaction
          ? await ApiService.unreactComment(comment.id)
          : await ApiService.reactComment(
              commentId: comment.id,
              reaction: reaction,
            );
      if (!mounted) return;
      setState(() {
        _comments = _comments
            .map(
              (item) => item.id == comment.id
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
      setState(() {
        _errorMessage = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to update reaction right now.';
      });
    } finally {
      if (mounted) {
        setState(() => _reactingCommentIds.remove(comment.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        Navigator.of(context).pop(_didCreateComment);
      },
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.sheetBackground,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.xxxl),
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.sm + bottomInset,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.78,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.post.title.isEmpty
                          ? 'Post comments'
                          : widget.post.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.sectionTitle.copyWith(fontSize: 17),
                    ),
                  ),
                  IconButton(
                    onPressed: () =>
                        Navigator.of(context).pop(_didCreateComment),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
              if (widget.post.content.trim().isNotEmpty) ...[
                Text(
                  widget.post.content.trim(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              Expanded(child: _buildCommentList()),
              if (_errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Text(
                    _errorMessage!,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.danger,
                    ),
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _creating ? null : _pickCommentImages,
                  style: TextButton.styleFrom(
                    backgroundColor: AppColors.surface,
                    foregroundColor: Colors.white70,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.lg),
                    ),
                  ),
                  icon: const Icon(
                    Icons.add_photo_alternate_outlined,
                    size: 18,
                  ),
                  label: Text(
                    _selectedImages.isEmpty
                        ? 'Attach images'
                        : '${_selectedImages.length} image(s) selected',
                  ),
                ),
              ),
              if (_selectedImages.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: _selectedImages
                      .map(
                        (file) => Container(
                          constraints: const BoxConstraints(maxWidth: 220),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: AppSpacing.xxs,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(AppRadii.lg),
                            border: Border.all(
                              color: AppColors.border.withValues(alpha: 0.65),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.image_outlined,
                                size: 14,
                                color: Colors.white70,
                              ),
                              const SizedBox(width: AppSpacing.xxs),
                              Flexible(
                                child: Text(
                                  file.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.caption.copyWith(
                                    color: Colors.white70,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xxs),
                              GestureDetector(
                                onTap: () => _removeSelectedImage(file),
                                child: const Icon(
                                  Icons.close_rounded,
                                  size: 14,
                                  color: Colors.white54,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(growable: false),
                ),
              ],
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  Expanded(
                    child: _InputField(
                      controller: _commentController,
                      hintText: 'Write a comment...',
                      minLines: 1,
                      maxLines: 3,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  TextButton(
                    onPressed: _creating ? null : _sendComment,
                    style: TextButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(76, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.lg),
                      ),
                    ),
                    child: _creating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Send',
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
        ),
      ),
    );
  }

  Widget _buildCommentList() {
    if (_loading && _comments.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (_errorMessage != null && _comments.isEmpty) {
      return _StateMessage(
        message: _errorMessage!,
        actionLabel: 'Retry',
        onAction: () => _loadComments(reset: true, showLoading: true),
      );
    }

    if (_comments.isEmpty) {
      return const _StateMessage(message: 'No comments yet.');
    }

    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      itemCount: _comments.length + 1,
      separatorBuilder: (context, index) =>
          const SizedBox(height: AppSpacing.xs),
      itemBuilder: (context, index) {
        if (index == _comments.length) {
          if (_loadingMore) {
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
          if (_hasMore) {
            return Center(
              child: TextButton(
                onPressed: () => _loadComments(reset: false),
                child: const Text('Load more'),
              ),
            );
          }
          return const SizedBox(height: AppSpacing.xs);
        }

        final comment = _comments[index];
        return Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadii.lg),
            border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                comment.authorName?.trim().isNotEmpty == true
                    ? comment.authorName!.trim()
                    : 'Community user',
                style: AppTextStyles.caption.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                comment.content.trim(),
                style: AppTextStyles.body.copyWith(
                  color: Colors.white.withValues(alpha: 0.86),
                  height: 1.3,
                ),
              ),
              if (comment.images.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                _CommentImageGrid(urls: comment.images),
              ],
              const SizedBox(height: AppSpacing.xxs),
              Row(
                children: [
                  _CommentReactionButton(
                    icon: Icons.thumb_up_alt_outlined,
                    count: comment.likeCount,
                    selected: comment.userReaction == CommunityReaction.like,
                    enabled: !_reactingCommentIds.contains(comment.id),
                    onTap: () =>
                        _toggleCommentReaction(comment, CommunityReaction.like),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  _CommentReactionButton(
                    icon: Icons.thumb_down_alt_outlined,
                    count: comment.dislikeCount,
                    selected: comment.userReaction == CommunityReaction.dislike,
                    enabled: !_reactingCommentIds.contains(comment.id),
                    onTap: () => _toggleCommentReaction(
                      comment,
                      CommunityReaction.dislike,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CommentImageGrid extends StatelessWidget {
  final List<String> urls;

  const _CommentImageGrid({required this.urls});

  @override
  Widget build(BuildContext context) {
    final visible = urls.take(4).toList(growable: false);
    final extraCount = urls.length - visible.length;
    final crossAxisCount = visible.length == 1 ? 1 : 2;
    final height = visible.length == 1 ? 136.0 : 176.0;

    return SizedBox(
      height: height,
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        itemCount: visible.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          mainAxisSpacing: AppSpacing.xs,
          crossAxisSpacing: AppSpacing.xs,
          childAspectRatio: visible.length == 1 ? 16 / 9 : 1.45,
        ),
        itemBuilder: (context, index) => Stack(
          fit: StackFit.expand,
          children: [
            AppNetworkImage(
              imageUrl: visible[index],
              width: double.infinity,
              height: double.infinity,
              borderRadius: BorderRadius.circular(AppRadii.md),
              fallback: _CommentImageFallback(compact: visible.length > 1),
            ),
            if (index == visible.length - 1 && extraCount > 0)
              Container(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.48),
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                alignment: Alignment.center,
                child: Text(
                  '+$extraCount',
                  style: AppTextStyles.bodyStrong.copyWith(
                    color: Colors.white,
                    fontSize: 20,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CommentImageFallback extends StatelessWidget {
  final bool compact;

  const _CommentImageFallback({this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.65)),
      ),
      child: Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: Colors.white54,
          size: compact ? 16 : 18,
        ),
      ),
    );
  }
}

class _CommentReactionButton extends StatelessWidget {
  final IconData icon;
  final int count;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  const _CommentReactionButton({
    required this.icon,
    required this.count,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : Colors.white70;
    return Material(
      color: selected
          ? AppColors.primary.withValues(alpha: 0.14)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadii.lg),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.xxs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: AppSpacing.xxs),
              Text(
                '$count',
                style: AppTextStyles.caption.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InputField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final int minLines;
  final int maxLines;

  const _InputField({
    required this.controller,
    required this.hintText,
    required this.minLines,
    required this.maxLines,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      minLines: minLines,
      maxLines: maxLines,
      style: AppTextStyles.body.copyWith(color: Colors.white),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: AppTextStyles.body.copyWith(color: AppColors.textHint),
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.s10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          borderSide: BorderSide(
            color: AppColors.border.withValues(alpha: 0.7),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          borderSide: BorderSide(
            color: AppColors.border.withValues(alpha: 0.7),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          borderSide: const BorderSide(color: AppColors.primary),
        ),
      ),
    );
  }
}
