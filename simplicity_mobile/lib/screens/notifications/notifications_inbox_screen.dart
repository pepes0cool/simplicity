import 'package:flutter/material.dart';

import '../../models/notification.dart';
import '../../services/api_service.dart';
import '../../services/notification_center_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';
import '../../widgets/app_network_image.dart';
import '../../widgets/app_state_widgets.dart';

class NotificationsInboxScreen extends StatefulWidget {
  final Future<void> Function(AppNotificationItem notification)?
  onOpenNotification;

  const NotificationsInboxScreen({super.key, this.onOpenNotification});

  @override
  State<NotificationsInboxScreen> createState() =>
      _NotificationsInboxScreenState();
}

class _NotificationsInboxScreenState extends State<NotificationsInboxScreen> {
  bool _loading = true;
  bool _markingAllRead = false;
  List<AppNotificationItem> _items = const [];
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadInbox();
  }

  Future<void> _loadInbox({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _loading = true;
        _errorMessage = null;
      });
    }

    try {
      final payload = await NotificationCenterService.instance.loadInbox(
        page: 1,
        pageSize: 50,
      );
      if (!mounted) return;
      setState(() {
        _items = payload.items;
        _loading = false;
        _errorMessage = null;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = 'Unable to load notifications right now.';
      });
    }
  }

  Future<void> _markItemRead(AppNotificationItem notification) async {
    if (notification.isRead) return;

    try {
      final updated = await NotificationCenterService.instance.markRead(
        notification.id,
      );
      if (!mounted) return;
      _replaceItem(
        updated ??
            notification.copyWith(isRead: true, readAt: DateTime.now().toUtc()),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _handleTapNotification(AppNotificationItem notification) async {
    AppNotificationItem next = notification;
    if (!notification.isRead) {
      try {
        final updated = await NotificationCenterService.instance.markRead(
          notification.id,
        );
        next =
            updated ??
            notification.copyWith(isRead: true, readAt: DateTime.now().toUtc());
        if (mounted) {
          _replaceItem(next);
        }
      } on ApiException catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    }

    if (!mounted) return;
    final canOpenTarget =
        widget.onOpenNotification != null &&
        ((next.deepLink?.trim().isNotEmpty ?? false) || next.entity != null);
    final action = await showModalBottomSheet<_NotificationSheetAction>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => _NotificationDetailSheet(
        notification: next,
        canOpenTarget: canOpenTarget,
      ),
    );
    if (!mounted || action != _NotificationSheetAction.openTarget) return;

    final onOpen = widget.onOpenNotification;
    if (onOpen != null) {
      await onOpen(next);
    }
  }

  Future<void> _markAllRead() async {
    if (_markingAllRead) return;
    setState(() => _markingAllRead = true);
    try {
      await NotificationCenterService.instance.markAllRead();
      if (!mounted) return;
      setState(() {
        _items = _items
            .map(
              (item) => item.isRead
                  ? item
                  : item.copyWith(isRead: true, readAt: DateTime.now().toUtc()),
            )
            .toList(growable: false);
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) {
        setState(() => _markingAllRead = false);
      }
    }
  }

  void _replaceItem(AppNotificationItem item) {
    setState(() {
      _items = _items
          .map((existing) => existing.id == item.id ? item : existing)
          .toList(growable: false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'NOTIFICATIONS',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                ValueListenableBuilder<int>(
                  valueListenable:
                      NotificationCenterService.instance.unreadCount,
                  builder: (context, unreadCount, child) {
                    if (unreadCount <= 0) {
                      return const SizedBox(width: 46);
                    }
                    return TextButton(
                      onPressed: _markingAllRead ? null : _markAllRead,
                      child: _markingAllRead
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.primary,
                              ),
                            )
                          : const Text(
                              'Mark all',
                              style: TextStyle(
                                fontFamily: 'Barlow',
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                    );
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _loadInbox(showLoading: false),
              color: AppColors.primary,
              backgroundColor: AppColors.surface,
              child: _buildBody(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading && _items.isEmpty) {
      return const AppLoadingState(label: 'Loading notifications...');
    }

    if (_errorMessage != null && _items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 80),
        children: [
          AppStateCard(
            icon: Icons.cloud_off_rounded,
            title: 'Unable to load notifications',
            message: _errorMessage!,
            isError: true,
            actionLabel: 'Try again',
            onAction: () => _loadInbox(showLoading: false),
            crossAxisAlignment: CrossAxisAlignment.center,
          ),
        ],
      );
    }

    if (_items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 80),
        children: const [
          AppStateCard(
            icon: Icons.notifications_none_rounded,
            title: 'No notifications yet',
            message:
                'When you receive workout reminders, meal plan updates, or community activity, they will appear here.',
            crossAxisAlignment: CrossAxisAlignment.center,
          ),
        ],
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      itemCount: _items.length,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final notification = _items[index];
        return _NotificationTile(
          notification: notification,
          onTap: () => _handleTapNotification(notification),
          onMarkRead: notification.isRead
              ? null
              : () => _markItemRead(notification),
        );
      },
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final AppNotificationItem notification;
  final VoidCallback onTap;
  final VoidCallback? onMarkRead;

  const _NotificationTile({
    required this.notification,
    required this.onTap,
    required this.onMarkRead,
  });

  @override
  Widget build(BuildContext context) {
    final titleColor = notification.isRead ? Colors.white70 : Colors.white;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.xl),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            color: notification.isRead
                ? AppColors.surface.withValues(alpha: 0.78)
                : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadii.xl),
            border: Border.all(
              color: notification.isRead
                  ? Colors.white10
                  : AppColors.primary.withValues(alpha: 0.35),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 38,
                  width: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.inputBackground,
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Icon(
                    _iconForType(notification.type),
                    size: 18,
                    color: notification.isRead
                        ? Colors.white54
                        : AppColors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              notification.title,
                              style: TextStyle(
                                fontFamily: 'Barlow',
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: titleColor,
                              ),
                            ),
                          ),
                          if (!notification.isRead)
                            Container(
                              margin: const EdgeInsets.only(top: 3),
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.primary,
                              ),
                            ),
                        ],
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
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            _formatRelativeTime(notification.createdAt),
                            style: const TextStyle(
                              fontFamily: 'Barlow',
                              fontSize: 12,
                              color: Colors.white54,
                            ),
                          ),
                          if (onMarkRead != null) ...[
                            const SizedBox(width: 12),
                            GestureDetector(
                              onTap: onMarkRead,
                              child: const Text(
                                'Mark as read',
                                style: TextStyle(
                                  fontFamily: 'Barlow',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                if (notification.imageUrl != null &&
                    notification.imageUrl!.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadii.sm),
                      child: AppNetworkImage(
                        imageUrl: notification.imageUrl,
                        width: 46,
                        height: 46,
                        fit: BoxFit.cover,
                        fallback: Container(
                          width: 46,
                          height: 46,
                          color: AppColors.inputBackground,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _NotificationSheetAction { openTarget }

class _NotificationDetailSheet extends StatelessWidget {
  final AppNotificationItem notification;
  final bool canOpenTarget;

  const _NotificationDetailSheet({
    required this.notification,
    required this.canOpenTarget,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.xl),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 42,
                    width: 42,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.inputBackground,
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Icon(
                      _iconForType(notification.type),
                      size: 20,
                      color: notification.isRead
                          ? Colors.white60
                          : AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          notification.title,
                          style: const TextStyle(
                            fontFamily: 'Barlow',
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _formatRelativeTime(notification.createdAt),
                          style: const TextStyle(
                            fontFamily: 'Barlow',
                            fontSize: 12,
                            color: Colors.white54,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (notification.imageUrl != null &&
                  notification.imageUrl!.trim().isNotEmpty) ...[
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  child: AppNetworkImage(
                    imageUrl: notification.imageUrl,
                    width: double.infinity,
                    height: 180,
                    fit: BoxFit.cover,
                    fallback: Container(
                      height: 180,
                      color: AppColors.inputBackground,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                notification.body,
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 14,
                  height: 1.5,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.white12),
                        foregroundColor: Colors.white70,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadii.md),
                        ),
                      ),
                      child: const Text(
                        'Close',
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  if (canOpenTarget) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(
                          context,
                        ).pop(_NotificationSheetAction.openTarget),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadii.md),
                          ),
                        ),
                        child: const Text(
                          'Open',
                          style: TextStyle(
                            fontFamily: 'Barlow',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

IconData _iconForType(String rawType) {
  switch (rawType.toUpperCase()) {
    case 'CONNECTION_REQUEST_RECEIVED':
    case 'CONNECTION_REQUEST_ACCEPTED':
      return Icons.group_add_rounded;
    case 'CONNECTION_REQUEST_REJECTED':
      return Icons.person_off_rounded;
    case 'DIRECT_MESSAGE_RECEIVED':
      return Icons.chat_bubble_outline_rounded;
    case 'PRO_APPLICATION_SUBMITTED':
    case 'PRO_APPLICATION_APPROVED':
    case 'PRO_APPLICATION_REJECTED':
      return Icons.verified_user_outlined;
    case 'POST_COMMENT_RECEIVED':
    case 'POST_REACTION_RECEIVED':
    case 'COMMENT_REACTION_RECEIVED':
      return Icons.forum_outlined;
    case 'CHALLENGE_JOIN_CONFIRMED':
    case 'CHALLENGE_ENDING_SOON':
    case 'CHALLENGE_MISSED_TODAY':
    case 'CHALLENGE_COMPLETED':
      return Icons.emoji_events_outlined;
    case 'WORKOUT_SHARED':
    case 'REMINDER_WORKOUT':
      return Icons.fitness_center_rounded;
    case 'MEAL_PLAN_SHARED':
    case 'REMINDER_MEAL':
      return Icons.restaurant_menu_rounded;
    case 'WELCOME':
      return Icons.check_circle_outline_rounded;
    case 'POST_COMMENTED':
    case 'COMMENT_REPLIED':
      return Icons.chat_bubble_outline_rounded;
    case 'SECURITY_ALERT':
      return Icons.security_rounded;
    default:
      return Icons.notifications_none_rounded;
  }
}

String _formatRelativeTime(DateTime dateTime) {
  final now = DateTime.now();
  final diff = now.difference(dateTime.toLocal());

  if (diff.inSeconds < 60) return 'Just now';
  if (diff.inMinutes < 60) {
    final mins = diff.inMinutes;
    return mins == 1 ? '1 minute ago' : '$mins minutes ago';
  }
  if (diff.inHours < 24) {
    final hours = diff.inHours;
    return hours == 1 ? '1 hour ago' : '$hours hours ago';
  }
  if (diff.inDays < 7) {
    final days = diff.inDays;
    return days == 1 ? 'Yesterday' : '$days days ago';
  }

  final month = dateTime.month.toString().padLeft(2, '0');
  final day = dateTime.day.toString().padLeft(2, '0');
  return '$month/$day/${dateTime.year}';
}
