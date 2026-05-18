import 'package:flutter/foundation.dart';

import '../models/user_settings.dart';
import 'api_service.dart';
import 'notification_center_service.dart';

class UserSettingsService {
  UserSettingsService._();

  static final UserSettingsService instance = UserSettingsService._();

  final ValueNotifier<UserSettings?> settings = ValueNotifier<UserSettings?>(
    null,
  );

  Future<UserSettings?> load({bool forceRefresh = false}) async {
    try {
      final loaded = await ApiService.fetchUserSettings(
        forceRefresh: forceRefresh,
      );
      settings.value = loaded;
      await NotificationCenterService.instance.applyPushPreference(
        loaded.pushNotificationsEnabled,
      );
      return loaded;
    } catch (_) {
      return settings.value;
    }
  }

  Future<UserSettings> update(UserSettings next) async {
    final updated = await ApiService.updateUserSettings(next);
    settings.value = updated;
    await NotificationCenterService.instance.applyPushPreference(
      updated.pushNotificationsEnabled,
    );
    return updated;
  }

  void clear() {
    settings.value = null;
  }
}
