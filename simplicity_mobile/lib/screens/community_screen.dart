import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:simplicity_mobile/models/challenge.dart';
import 'package:simplicity_mobile/models/chat.dart';
import 'package:simplicity_mobile/models/community.dart';
import 'package:simplicity_mobile/models/public_user_profile.dart';
import 'package:simplicity_mobile/screens/challenge_detail_screen.dart';
import 'package:simplicity_mobile/screens/chat_screen.dart';
import 'package:simplicity_mobile/screens/public_user_profile_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:simplicity_mobile/utils/friendly_error_message.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/widgets/app_network_image.dart';
import 'package:simplicity_mobile/widgets/app_state_widgets.dart';
import 'package:simplicity_mobile/widgets/community/forum_post_tile.dart';
import 'package:simplicity_mobile/widgets/community/nearby_user_tile.dart';
import 'package:simplicity_mobile/widgets/community/pending_request_tile.dart';

part "community_screen_controller.dart";
part "community_screen_tabs.dart";
part "community_screen_widgets.dart";
part "community_screen_sheets.dart";

class CommunityScreen extends StatefulWidget {
  static final ValueNotifier<_ChallengeNotificationRequest?>
  _challengeNotificationRequest = ValueNotifier<_ChallengeNotificationRequest?>(
    null,
  );

  const CommunityScreen({super.key});

  static void requestChallengeFromNotification({
    required int challengeId,
    String action = 'progress',
  }) {
    _challengeNotificationRequest.value = _ChallengeNotificationRequest(
      challengeId: challengeId,
      action: action,
    );
  }

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _ChallengeNotificationRequest {
  final int challengeId;
  final String action;

  const _ChallengeNotificationRequest({
    required this.challengeId,
    required this.action,
  });
}

enum _CommunityTab { forum, nearby, requests, chats }

class _CommunityScreenState extends State<CommunityScreen>
    with WidgetsBindingObserver {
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
  final Map<int, ChallengeProgress> _challengeProgressById =
      <int, ChallengeProgress>{};
  final Set<int> _loadingChallengeProgressIds = <int>{};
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
  final Set<int> _cancellingUserIds = <int>{};
  final Set<int> _requestedUserIds = <int>{};
  Timer? _nearbyCooldownTimer;
  bool _nearbyHasMore = true;
  int _nearbyPage = 1;

  bool _requestsInitialized = false;
  bool _requestsLoading = false;
  String? _requestsError;
  List<PendingConnectionRequest> _pendingRequests = const [];
  final Set<int> _processingRequestUserIds = <int>{};
  Timer? _requestsPollingTimer;

  bool _chatsInitialized = false;
  bool _chatsLoading = false;
  String? _chatsError;
  List<ActiveConnection> _connections = const [];
  final Set<int> _disconnectingUserIds = {};
  Timer? _chatsPollingTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    CommunityScreen._challengeNotificationRequest.addListener(
      _handleChallengeNotificationRequest,
    );
    ChatScreen.conversationChangeTick.addListener(_handleConversationChange);
    _loadForums();
    _loadChallenges();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_consumeChallengeNotificationRequest());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    CommunityScreen._challengeNotificationRequest.removeListener(
      _handleChallengeNotificationRequest,
    );
    ChatScreen.conversationChangeTick.removeListener(_handleConversationChange);
    _nearbyCooldownTimer?.cancel();
    _requestsPollingTimer?.cancel();
    _chatsPollingTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_activeTab == _CommunityTab.requests) {
        _loadPendingRequests(showLoading: false);
      } else if (_activeTab == _CommunityTab.chats && _chatsInitialized) {
        _loadConnections(showLoading: false);
      }
    }
  }

  void _handleConversationChange() {
    if (mounted && _chatsInitialized) {
      _loadConnections(showLoading: false);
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
                _CommunityTab.chats => _buildChatsTab(),
              },
            ),
          ),
        ],
      ),
    );
  }
}
