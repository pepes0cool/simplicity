import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/notification.dart';
import '../../theme/app_colors.dart';

class InAppNotificationPopupPresenter {
  Timer? _autoDismissTimer;
  bool _isShowing = false;

  void dispose() {
    _autoDismissTimer?.cancel();
  }

  void show(
    BuildContext context,
    AppNotificationItem notification, {
    required VoidCallback onOpen,
  }) {
    if (_isShowing) return;

    _isShowing = true;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentMaterialBanner();

    messenger.showMaterialBanner(
      MaterialBanner(
        backgroundColor: const Color(0xFF181A1D),
        leading: const Icon(
          Icons.notifications_active_rounded,
          color: AppColors.primary,
        ),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              notification.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              notification.body,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontSize: 13,
                color: Colors.white70,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              _dismiss(messenger);
            },
            child: const Text(
              'Dismiss',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontWeight: FontWeight.w600,
                color: Colors.white70,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              _dismiss(messenger);
              onOpen();
            },
            child: const Text(
              'Open',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );

    _autoDismissTimer?.cancel();
    _autoDismissTimer = Timer(const Duration(seconds: 5), () {
      _dismiss(messenger);
    });
  }

  void _dismiss(ScaffoldMessengerState messenger) {
    _autoDismissTimer?.cancel();
    messenger.hideCurrentMaterialBanner();
    _isShowing = false;
  }
}
