import 'package:flutter/foundation.dart';

import '../models/notification.dart';
import 'api_service.dart';

class NotificationDeviceTokenPayload {
  final String platform;
  final String pushToken;
  final String? deviceId;
  final String? appVersion;

  const NotificationDeviceTokenPayload({
    required this.platform,
    required this.pushToken,
    this.deviceId,
    this.appVersion,
  });
}

typedef NotificationDeviceTokenProvider =
    Future<NotificationDeviceTokenPayload?> Function();

class NotificationCenterService {
  NotificationCenterService._();

  static final NotificationCenterService instance =
      NotificationCenterService._();

  final ValueNotifier<int> unreadCount = ValueNotifier<int>(0);

  NotificationDeviceTokenProvider? _deviceTokenProvider;
  String? _activePushToken;
  bool _pushNotificationsEnabled = true;
  final Set<int> _foregroundPopupShownIds = <int>{};

  void configureDeviceTokenProvider(NotificationDeviceTokenProvider provider) {
    _deviceTokenProvider = provider;
  }

  Future<void> bootstrapForAuthenticatedUser() async {
    await refreshUnreadCount();
    await registerPushTokenIfAvailable();
  }

  Future<void> applyPushPreference(bool enabled) async {
    _pushNotificationsEnabled = enabled;
    if (enabled) {
      await registerPushTokenIfAvailable();
      return;
    }
    await deactivateCurrentPushToken();
  }

  Future<void> refreshUnreadCount() async {
    try {
      unreadCount.value = await ApiService.getUnreadNotificationCount();
    } on ApiException {
      // Ignore transient failures. The next polling cycle can recover.
    }
  }

  Future<AppNotificationInboxPage> loadInbox({
    int page = 1,
    int pageSize = 20,
    bool unreadOnly = false,
  }) async {
    final payload = await ApiService.listNotifications(
      page: page,
      pageSize: pageSize,
      unreadOnly: unreadOnly,
    );
    unreadCount.value = payload.unreadCount;
    return payload;
  }

  Future<AppNotificationItem?> markRead(int notificationId) async {
    final updated = await ApiService.markNotificationRead(notificationId);
    await refreshUnreadCount();
    return updated;
  }

  Future<int> markManyRead(List<int> notificationIds) async {
    if (notificationIds.isEmpty) return 0;
    final updatedCount = await ApiService.markNotificationsRead(
      notificationIds,
    );
    await refreshUnreadCount();
    return updatedCount;
  }

  Future<int> markAllRead() async {
    final updatedCount = await ApiService.markAllNotificationsRead();
    unreadCount.value = 0;
    return updatedCount;
  }

  Future<AppNotificationItem?> pickForegroundPopupCandidate() async {
    final page = await loadInbox(page: 1, pageSize: 20, unreadOnly: true);
    for (final item in page.items) {
      if (item.isRead) continue;
      // Show foreground banners for high and normal priority.
      // Low-priority items stay inbox-only.
      if (item.priority == AppNotificationPriority.low) continue;
      if (_foregroundPopupShownIds.contains(item.id)) continue;
      _foregroundPopupShownIds.add(item.id);
      return item;
    }
    return null;
  }

  Future<void> registerPushTokenIfAvailable() async {
    if (!_pushNotificationsEnabled) return;
    final provider = _deviceTokenProvider;
    if (provider == null) return;

    try {
      final payload = await provider();
      final token = payload?.pushToken.trim() ?? '';
      if (token.isEmpty) return;
      if (_activePushToken == token) return;

      await ApiService.registerNotificationDeviceToken(
        platform: payload!.platform.trim().toLowerCase(),
        pushToken: token,
        deviceId: payload.deviceId,
        appVersion: payload.appVersion,
      );
      _activePushToken = token;
    } on ApiException {
      // Keep the app usable when push setup is unavailable.
    }
  }

  Future<void> deactivateCurrentPushToken() async {
    String tokenToDeactivate = _activePushToken ?? '';
    final provider = _deviceTokenProvider;

    if (tokenToDeactivate.isEmpty && provider != null) {
      try {
        final payload = await provider();
        tokenToDeactivate = payload?.pushToken.trim() ?? '';
      } catch (_) {
        tokenToDeactivate = '';
      }
    }

    if (tokenToDeactivate.isEmpty) {
      _activePushToken = null;
      return;
    }

    try {
      await ApiService.deactivateNotificationDeviceToken(
        pushToken: tokenToDeactivate,
      );
    } on ApiException {
      // Keep the app usable when push setup is unavailable.
    } finally {
      _activePushToken = null;
    }
  }

  Future<void> deactivatePushTokenOnLogout() async {
    await deactivateCurrentPushToken();
    resetSessionState();
  }

  void resetSessionState() {
    _activePushToken = null;
    _foregroundPopupShownIds.clear();
    unreadCount.value = 0;
  }
}
