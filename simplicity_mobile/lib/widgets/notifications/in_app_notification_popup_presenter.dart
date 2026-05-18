import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/notification.dart';
import '../../theme/app_colors.dart';

class InAppNotificationPopupPresenter {
  Timer? _autoDismissTimer;
  OverlayEntry? _entry;
  GlobalKey<_InAppNotificationOverlayState>? _overlayKey;
  Future<void>? _closingFuture;

  void dispose() {
    _autoDismissTimer?.cancel();
    _entry?.remove();
    _entry = null;
    _overlayKey = null;
    _closingFuture = null;
  }

  Future<void> show(
    BuildContext context,
    AppNotificationItem notification, {
    required VoidCallback onOpen,
  }) async {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    await _animateOutAndRemove();

    final key = GlobalKey<_InAppNotificationOverlayState>();
    final entry = OverlayEntry(
      builder: (context) => _InAppNotificationOverlay(
        key: key,
        notification: notification,
        onDismiss: () {
          _animateOutAndRemove();
        },
        onOpen: () async {
          await _animateOutAndRemove();
          onOpen();
        },
      ),
    );
    _overlayKey = key;
    _entry = entry;
    overlay.insert(entry);

    _autoDismissTimer?.cancel();
    _autoDismissTimer = Timer(const Duration(seconds: 5), () {
      _animateOutAndRemove();
    });
  }

  Future<void> _animateOutAndRemove() {
    if (_closingFuture != null) return _closingFuture!;
    final entry = _entry;
    final state = _overlayKey?.currentState;
    if (entry == null) return Future.value();

    _autoDismissTimer?.cancel();
    _autoDismissTimer = null;
    _entry = null;
    _overlayKey = null;

    final future = () async {
      if (state != null && state.mounted) {
        await state.playReverse();
      }
      entry.remove();
    }();
    _closingFuture = future.whenComplete(() => _closingFuture = null);
    return _closingFuture!;
  }
}

class _InAppNotificationOverlay extends StatefulWidget {
  final AppNotificationItem notification;
  final VoidCallback onDismiss;
  final VoidCallback onOpen;

  const _InAppNotificationOverlay({
    super.key,
    required this.notification,
    required this.onDismiss,
    required this.onOpen,
  });

  @override
  State<_InAppNotificationOverlay> createState() =>
      _InAppNotificationOverlayState();
}

class _InAppNotificationOverlayState extends State<_InAppNotificationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slideAnimation;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 180),
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -0.22),
      end: Offset.zero,
    ).animate(curved);
    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(curved);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> playReverse() async {
    if (!mounted) return;
    if (_controller.status == AnimationStatus.dismissed ||
        _controller.status == AnimationStatus.reverse) {
      return;
    }
    await _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final top = mediaQuery.padding.top + 10;

    return Positioned(
      top: top,
      left: 14,
      right: 14,
      child: SafeArea(
        top: false,
        bottom: false,
        child: SlideTransition(
          position: _slideAnimation,
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: Material(
              color: Colors.transparent,
              child: Dismissible(
                key: ValueKey('notification-${widget.notification.id}'),
                direction: DismissDirection.up,
                onDismissed: (_) => widget.onDismiss(),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xF21A1B20),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 24,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: BackdropFilter(
                      filter: ColorFilter.mode(
                        Colors.black.withValues(alpha: 0.04),
                        BlendMode.srcOver,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(
                                  alpha: 0.14,
                                ),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: const Icon(
                                Icons.notifications_active_rounded,
                                color: AppColors.primary,
                                size: 21,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    widget.notification.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: 'Barlow',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                      height: 1.15,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    widget.notification.body,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: 'Barlow',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.white70,
                                      height: 1.28,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      TextButton(
                                        onPressed: widget.onDismiss,
                                        style: TextButton.styleFrom(
                                          minimumSize: const Size(0, 34),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                          ),
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        child: const Text(
                                          'Dismiss',
                                          style: TextStyle(
                                            fontFamily: 'Barlow',
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white70,
                                          ),
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: widget.onOpen,
                                        style: TextButton.styleFrom(
                                          minimumSize: const Size(0, 34),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                          ),
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        child: const Text(
                                          'Open',
                                          style: TextStyle(
                                            fontFamily: 'Barlow',
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
