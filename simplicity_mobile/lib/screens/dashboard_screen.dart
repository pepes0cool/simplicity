import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/chat.dart';
import 'package:simplicity_mobile/models/notification.dart';
import 'package:simplicity_mobile/screens/ai_plan_screen.dart';
import 'package:simplicity_mobile/screens/chat_screen.dart';
import 'package:simplicity_mobile/screens/community_screen.dart';
import 'package:simplicity_mobile/screens/notifications/notifications_inbox_screen.dart';
import 'package:simplicity_mobile/screens/subscription_screen.dart';
import 'package:simplicity_mobile/screens/workout_detail_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/services/app_intro_service.dart';
import 'package:simplicity_mobile/services/location_permission_service.dart';
import 'package:simplicity_mobile/services/notification_center_service.dart';
import 'package:simplicity_mobile/services/push_notification_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/screens/workout_screen.dart';
import 'package:simplicity_mobile/screens/meal_screen.dart';
import 'package:simplicity_mobile/screens/home_screen.dart';
import 'package:simplicity_mobile/screens/profile_screen.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/utils/status_bar_helper.dart';
import 'package:simplicity_mobile/widgets/app_bottom_nav.dart';
import 'package:simplicity_mobile/widgets/app_intro/app_intro_sheet.dart';
import 'package:simplicity_mobile/widgets/notifications/in_app_notification_popup_presenter.dart';

class DashboardScreen extends StatefulWidget {
  final int initialIndex;
  static final ValueNotifier<int?> _requestedTabIndex = ValueNotifier<int?>(
    null,
  );

  const DashboardScreen({super.key, this.initialIndex = 0});

  static void switchToExistingTab(BuildContext context, int index) {
    _requestedTabIndex.value = index;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.popUntil((route) => route.isFirst);
    }
  }

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  static const int _workoutsTabIndex = 1;
  static const int _mealsTabIndex = 2;
  static const int _communityTabIndex = 3;
  static const int _profileTabIndex = 4;
  static const int _inboxTabIndex = 5;

  late final List<_NavDestination> _destinations;
  late final List<Widget?> _pages;
  final InAppNotificationPopupPresenter _popupPresenter =
      InAppNotificationPopupPresenter();
  Timer? _notificationPollingTimer;
  StreamSubscription<PushOpenRequest>? _foregroundPushSubscription;
  bool _isForeground = true;
  bool _isPollingNotifications = false;
  bool _appIntroChecked = false;
  bool _locationPromptHandled = false;

  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    StatusBarHelper.show();
    _destinations = [
      _NavDestination(
        label: 'Home',
        headerTitle: 'DASHBOARD',
        builder: (context) => HomeScreen(
          onOpenMeals: () => _switchToTab(_mealsTabIndex),
          onOpenWorkouts: () => _switchToTab(_workoutsTabIndex),
        ),
        showHeader: false,
      ),
      _NavDestination(
        label: 'Workouts',
        headerTitle: 'WORKOUT LIST',
        builder: (context) => const WorkoutScreen(),
        showHeader: false,
      ),
      _NavDestination(
        label: 'Meal plans',
        headerTitle: 'MEAL PLANS',
        builder: (context) => const MealScreen(),
      ),
      _NavDestination(
        label: 'Community',
        headerTitle: 'COMMUNITY',
        builder: (context) => const CommunityScreen(),
      ),
      _NavDestination(
        label: 'Profile',
        headerTitle: 'PROFILE',
        builder: (context) => const ProfileScreen(),
        showHeader: false,
      ),
      _NavDestination(
        label: 'Inbox',
        headerTitle: 'NOTIFICATIONS',
        builder: (context) => NotificationsInboxScreen(
          onOpenNotification: _openNotificationTarget,
        ),
        showHeader: false,
      ),
    ];
    _currentIndex = widget.initialIndex.clamp(0, _destinations.length - 1);
    _pages = List<Widget?>.filled(_destinations.length, null, growable: false);
    _pages[_currentIndex] = _buildPage(_currentIndex);
    DashboardScreen._requestedTabIndex.addListener(_handleRequestedTabChange);
    PushNotificationService.instance.pendingOpenRequest.addListener(
      _handlePendingPushOpenRequest,
    );
    _foregroundPushSubscription = PushNotificationService
        .instance
        .foregroundOpenRequests
        .listen(_handleForegroundPushRequest);
    unawaited(_bootstrapNotifications());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_maybeShowAppIntro());
      unawaited(_maybePromptForLocation());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    DashboardScreen._requestedTabIndex.removeListener(
      _handleRequestedTabChange,
    );
    PushNotificationService.instance.pendingOpenRequest.removeListener(
      _handlePendingPushOpenRequest,
    );
    _foregroundPushSubscription?.cancel();
    _notificationPollingTimer?.cancel();
    _popupPresenter.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = state == AppLifecycleState.resumed;
    if (_isForeground) {
      // Refresh badge count immediately on foreground, regardless of which
      // tab is active, then attempt a popup if appropriate.
      unawaited(NotificationCenterService.instance.refreshUnreadCount());
      unawaited(_pollForegroundNotificationPopup());
    }
  }

  void _handleRequestedTabChange() {
    final requestedIndex = DashboardScreen._requestedTabIndex.value;
    if (requestedIndex == null) return;

    final nextIndex = requestedIndex.clamp(0, _destinations.length - 1);
    DashboardScreen._requestedTabIndex.value = null;

    _switchToTab(nextIndex);
  }

  void _switchToTab(int index) {
    if (!mounted || _currentIndex == index) return;
    setState(() {
      _currentIndex = index;
      if (index == _inboxTabIndex) {
        _pages[index] = _buildPage(index);
      } else {
        _pages[index] ??= _buildPage(index);
      }
    });
    // Opportunistically check for pending notifications on every tab switch.
    // Non-blocking; failures are silenced inside the method.
    if (index != _inboxTabIndex) {
      unawaited(_pollForegroundNotificationPopup());
    }
  }

  void _handlePendingPushOpenRequest() {
    final request = PushNotificationService.instance
        .consumePendingOpenRequest();
    if (request == null) return;
    unawaited(
      _openNotificationRoute(
        deepLink: request.deepLink,
        entity: request.entity,
      ),
    );
  }

  void _handleForegroundPushRequest(PushOpenRequest request) {
    unawaited(NotificationCenterService.instance.refreshUnreadCount());
    unawaited(_pollForegroundNotificationPopup());
  }

  Future<void> _bootstrapNotifications() async {
    await NotificationCenterService.instance.bootstrapForAuthenticatedUser();
    if (!mounted) return;
    _notificationPollingTimer?.cancel();
    _notificationPollingTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _pollForegroundNotificationPopup(),
    );
    await _pollForegroundNotificationPopup();
    _handlePendingPushOpenRequest();
  }

  Future<void> _maybeShowAppIntro() async {
    if (_appIntroChecked || !mounted) return;
    _appIntroChecked = true;
    final shouldShow = await AppIntroService.shouldShowAfterSignup();
    if (!mounted || !shouldShow) return;

    await showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.sheetBackground,
      barrierColor: Colors.black.withValues(alpha: 0.62),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xxl)),
      ),
      builder: (_) => AppIntroSheet(onComplete: AppIntroService.complete),
    );
  }

  Future<void> _maybePromptForLocation() async {
    if (!mounted || _locationPromptHandled) return;

    final profile = await ApiService.fetchUserProfile(forceRefresh: true);
    if (!mounted || profile == null) return;
    if (profile.latitude != null && profile.longitude != null) {
      _locationPromptHandled = true;
      return;
    }

    _locationPromptHandled = true;
    final shouldEnable = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xxl)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.xl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Enable Nearby Location',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                const Text(
                  'Allow location access so Simplicity can save your coordinates and show nearby users in the community tab.',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 14,
                    height: 1.5,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.lg),
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text(
                      'Allow location',
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.borderStrong),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.lg),
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text(
                      'Not now',
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontWeight: FontWeight.w600,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (shouldEnable != true || !mounted) return;
    await _syncUserLocation();
  }

  Future<void> _syncUserLocation() async {
    final messenger = ScaffoldMessenger.of(context);

    try {
      final status = await LocationPermissionService.ensureUserLocationSaved();
      if (!mounted) return;

      switch (status) {
        case LocationSyncStatus.updated:
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Location saved. Nearby users are now available.'),
            ),
          );
          break;
        case LocationSyncStatus.alreadyAvailable:
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Your location is already up to date.'),
            ),
          );
          break;
        case LocationSyncStatus.denied:
          messenger.showSnackBar(
            const SnackBar(
              content: Text(
                'Location permission was denied. You can enable it later from settings.',
              ),
            ),
          );
          break;
        case LocationSyncStatus.deniedForever:
          await _showLocationSettingsDialog(
            title: 'Location Permission Blocked',
            message:
                'Location permission is permanently denied. Open app settings to enable it for Nearby.',
            openSettings: LocationPermissionService.openAppSettings,
          );
          break;
        case LocationSyncStatus.serviceDisabled:
          await _showLocationSettingsDialog(
            title: 'Turn On Location Services',
            message:
                'Location services are turned off. Enable them to save your coordinates for Nearby.',
            openSettings: LocationPermissionService.openLocationSettings,
          );
          break;
        case LocationSyncStatus.unavailable:
          messenger.showSnackBar(
            const SnackBar(
              content: Text(
                'Could not access your profile to save location right now.',
              ),
            ),
          );
          break;
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Unable to save your location right now.'),
        ),
      );
    }
  }

  Future<void> _showLocationSettingsDialog({
    required String title,
    required String message,
    required Future<void> Function() openSettings,
  }) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(
            title,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          content: Text(
            message,
            style: const TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white70,
              height: 1.5,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Later',
                style: TextStyle(color: Colors.white70),
              ),
            ),
            TextButton(
              onPressed: () async {
                Navigator.of(context).pop();
                await openSettings();
              },
              child: const Text(
                'Open settings',
                style: TextStyle(color: AppColors.primary),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _pollForegroundNotificationPopup() async {
    if (!_isForeground || _currentIndex == _inboxTabIndex) return;
    if (_isPollingNotifications) return;
    _isPollingNotifications = true;

    try {
      final candidate = await NotificationCenterService.instance
          .pickForegroundPopupCandidate();
      if (!mounted || candidate == null) return;
      if (_shouldSuppressForegroundPopup(candidate)) return;
      _popupPresenter.show(
        context,
        candidate,
        onOpen: () {
          unawaited(_openNotificationTarget(candidate));
        },
      );
    } on ApiException {
      // Silent failure to keep the dashboard stable.
    } finally {
      _isPollingNotifications = false;
    }
  }

  bool _shouldSuppressForegroundPopup(AppNotificationItem notification) {
    final entity = notification.entity;
    if (entity == null || !_isChatNotificationEntity(entity)) return false;
    return entity.id == ChatScreen.activeConversationId.value;
  }

  Future<void> _openNotificationTarget(AppNotificationItem notification) async {
    if (!notification.isRead) {
      try {
        await NotificationCenterService.instance.markRead(notification.id);
      } on ApiException {
        // Ignore mark-read errors and still attempt navigation.
      }
    }

    await _openNotificationRoute(
      deepLink: notification.deepLink,
      entity: notification.entity,
    );
  }

  bool _isChatNotificationEntity(AppNotificationEntity entity) {
    final type = entity.type.toLowerCase();
    return type == 'chat_conversation' ||
        type == 'conversation' ||
        type == 'chat' ||
        type == 'message';
  }

  Future<bool> _openChatNotification(AppNotificationEntity entity) async {
    try {
      final conversations = await ApiService.listChatConversations();
      ChatConversation? target;
      for (final conversation in conversations) {
        if (conversation.id == entity.id) {
          target = conversation;
          break;
        }
      }

      if (!mounted) return true;
      if (target == null) {
        _switchToTab(_communityTabIndex);
        return true;
      }

      await Navigator.of(context).push(
        softFadeSlideRoute(
          ChatScreen(
            otherUserId: target.otherUserId,
            otherUserName: target.otherUserName,
            otherUserProfilePicture: target.otherUserProfilePicture,
            otherUserRole: target.otherUserRole,
            conversationId: target.id,
          ),
        ),
      );
      return true;
    } on ApiException {
      if (mounted) _switchToTab(_communityTabIndex);
      return true;
    }
  }

  Future<void> _openNotificationRoute({
    String? deepLink,
    AppNotificationEntity? entity,
  }) async {
    final normalizedDeepLink = deepLink?.trim();
    final path = normalizedDeepLink == null || normalizedDeepLink.isEmpty
        ? null
        : (Uri.tryParse(normalizedDeepLink)?.path ?? normalizedDeepLink);

    if (entity != null && _isChatNotificationEntity(entity)) {
      final handled = await _openChatNotification(entity);
      if (handled) return;
    }

    if (path != null && path.isNotEmpty) {
      final segments = path
          .split('/')
          .where((segment) => segment.trim().isNotEmpty)
          .toList(growable: false);

      if (segments.isNotEmpty) {
        final root = segments.first.toLowerCase();

        if (root == 'workouts' || root == 'workout') {
          final id = segments.length > 1 ? int.tryParse(segments[1]) : null;
          if (id != null) {
            if (!mounted) return;
            await Navigator.of(
              context,
            ).push(softFadeSlideRoute(WorkoutDetailScreen(workoutId: id)));
            return;
          }
          _switchToTab(_workoutsTabIndex);
          return;
        }

        if (root == 'meal_plans' ||
            root == 'meals' ||
            root == 'nutrition' ||
            root == 'meal-plans') {
          final id = segments.length > 1 ? int.tryParse(segments[1]) : null;
          if (id != null) {
            MealScreen.requestMealPlanFromNotification(mealPlanId: id);
          }
          _switchToTab(_mealsTabIndex);
          return;
        }

        if (root == 'subscription' ||
            root == 'subscriptions' ||
            root == 'membership') {
          if (!mounted) return;
          await Navigator.of(
            context,
          ).push(softFadeSlideRoute(const SubscriptionScreen()));
          return;
        }

        if (root == 'connections' ||
            root == 'community' ||
            root == 'chat' ||
            root == 'chats' ||
            root == 'request' ||
            root == 'requests' ||
            root == 'challenge' ||
            root == 'challenges' ||
            root == 'forums' ||
            root == 'posts') {
          if ((root == 'challenge' || root == 'challenges') &&
              segments.length > 1) {
            final challengeId = int.tryParse(segments[1]);
            if (challengeId != null) {
              final action = segments.length > 2 ? segments[2] : 'progress';
              CommunityScreen.requestChallengeFromNotification(
                challengeId: challengeId,
                action: action,
              );
            }
          }
          _switchToTab(_communityTabIndex);
          return;
        }

        if (root == 'ai-plans' || root == 'ai_plan') {
          final id = segments.length > 1 ? int.tryParse(segments[1]) : null;
          if (id != null) {
            try {
              final plan = await ApiService.getAiPlanCalendar(id);
              if (!mounted) return;
              await Navigator.of(
                context,
              ).push(softFadeSlideRoute(AiPlanScreen(plan: plan)));
              return;
            } catch (_) {}
          }
          _switchToTab(_profileTabIndex);
          return;
        }

        if (root == 'profile' || root == 'account' || root == 'pro') {
          _switchToTab(_profileTabIndex);
          return;
        }
      }
    }

    if (entity != null) {
      final type = entity.type.toLowerCase();
      if (type == 'workout') {
        if (!mounted) return;
        await Navigator.of(
          context,
        ).push(softFadeSlideRoute(WorkoutDetailScreen(workoutId: entity.id)));
        return;
      }
      if (type == 'meal_plan' || type == 'meal') {
        if (entity.id > 0) {
          MealScreen.requestMealPlanFromNotification(mealPlanId: entity.id);
        }
        _switchToTab(_mealsTabIndex);
        return;
      }
      if (type == 'subscription') {
        if (!mounted) return;
        await Navigator.of(
          context,
        ).push(softFadeSlideRoute(const SubscriptionScreen()));
        return;
      }
      if (type == 'connection_request' ||
          type == 'connection' ||
          type == 'forum' ||
          type == 'post' ||
          type == 'comment' ||
          type == 'challenge') {
        _switchToTab(_communityTabIndex);
        return;
      }
      if (type == 'ai_plan') {
        if (entity.id > 0) {
          try {
            final plan = await ApiService.getAiPlanCalendar(entity.id);
            if (!mounted) return;
            await Navigator.of(
              context,
            ).push(softFadeSlideRoute(AiPlanScreen(plan: plan)));
            return;
          } catch (_) {}
        }
        _switchToTab(_profileTabIndex);
        return;
      }
      if (type == 'user' || type == 'professional_application') {
        _switchToTab(_profileTabIndex);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.inputBackground,
      body: IndexedStack(
        index: _currentIndex,
        children: List<Widget>.generate(
          _destinations.length,
          (index) => _pageFor(index),
          growable: false,
        ),
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: _currentIndex,
        onChanged: _switchToTab,
      ),
    );
  }

  Widget _pageFor(int index) {
    return _pages[index] ?? const SizedBox.shrink();
  }

  Widget _buildPage(int index) {
    final destination = _destinations[index];
    if (!destination.showHeader) {
      return destination.builder(context);
    }
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
            child: Center(
              child: Text(
                destination.headerTitle,
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(child: destination.builder(context)),
        ],
      ),
    );
  }
}

class _NavDestination {
  final String label;
  final String headerTitle;
  final WidgetBuilder builder;
  final bool showHeader;

  const _NavDestination({
    required this.label,
    required this.headerTitle,
    required this.builder,
    this.showHeader = true,
  });
}
