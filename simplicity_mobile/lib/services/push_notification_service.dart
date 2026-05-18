import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';
import '../models/notification.dart';
import 'notification_center_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
  }
}

class PushOpenRequest {
  final String? deepLink;
  final AppNotificationEntity? entity;

  const PushOpenRequest({this.deepLink, this.entity});
}

class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();

  final ValueNotifier<PushOpenRequest?> pendingOpenRequest =
      ValueNotifier<PushOpenRequest?>(null);
  final StreamController<PushOpenRequest> _foregroundOpenRequestsController =
      StreamController<PushOpenRequest>.broadcast();

  Stream<PushOpenRequest> get foregroundOpenRequests =>
      _foregroundOpenRequestsController.stream;

  bool _initialized = false;
  bool _firebaseReady = false;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    if (kIsWeb) return;

    if (defaultTargetPlatform != TargetPlatform.android) {
      return;
    }

    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    _firebaseReady = true;

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    NotificationCenterService.instance.configureDeviceTokenProvider(
      _buildTokenPayload,
    );

    await _requestPermission();

    FirebaseMessaging.instance.onTokenRefresh.listen((_) {
      unawaited(
        NotificationCenterService.instance.registerPushTokenIfAvailable(),
      );
    });

    FirebaseMessaging.onMessage.listen((message) {
      unawaited(NotificationCenterService.instance.refreshUnreadCount());
      final request = _requestFromMessage(message);
      if (request != null) {
        _foregroundOpenRequestsController.add(request);
      }
      _publishOpenRequest(message, markAsPending: false);
    });

    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      unawaited(NotificationCenterService.instance.refreshUnreadCount());
      _publishOpenRequest(message, markAsPending: true);
    });

    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      _publishOpenRequest(initialMessage, markAsPending: true);
    }
  }

  PushOpenRequest? consumePendingOpenRequest() {
    final request = pendingOpenRequest.value;
    pendingOpenRequest.value = null;
    return request;
  }

  Future<void> _requestPermission() async {
    if (!_firebaseReady) return;
    await FirebaseMessaging.instance.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: Platform.isIOS,
      sound: true,
    );
  }

  Future<NotificationDeviceTokenPayload?> _buildTokenPayload() async {
    if (!_firebaseReady || kIsWeb) return null;
    if (!Platform.isAndroid && !Platform.isIOS) return null;

    if (Platform.isIOS) {
      final apnsToken = await FirebaseMessaging.instance.getAPNSToken();
      if (apnsToken == null || apnsToken.trim().isEmpty) {
        return null;
      }
    }

    final fcmToken = await FirebaseMessaging.instance.getToken();
    if (fcmToken == null || fcmToken.trim().isEmpty) {
      return null;
    }

    return NotificationDeviceTokenPayload(
      platform: Platform.isIOS ? 'ios' : 'android',
      pushToken: fcmToken,
    );
  }

  void _publishOpenRequest(
    RemoteMessage message, {
    required bool markAsPending,
  }) {
    final request = _requestFromMessage(message);
    if (request == null || !markAsPending) return;
    pendingOpenRequest.value = request;
  }

  PushOpenRequest? _requestFromMessage(RemoteMessage message) {
    final data = message.data;
    final deepLink = data['deep_link']?.toString().trim();
    final entityType = data['entity_type']?.toString().trim();
    final entityId = int.tryParse(data['entity_id']?.toString() ?? '');

    if ((deepLink == null || deepLink.isEmpty) &&
        (entityType == null || entityType.isEmpty || entityId == null)) {
      return null;
    }

    return PushOpenRequest(
      deepLink: (deepLink == null || deepLink.isEmpty) ? null : deepLink,
      entity: (entityType == null || entityType.isEmpty || entityId == null)
          ? null
          : AppNotificationEntity(type: entityType, id: entityId),
    );
  }
}
