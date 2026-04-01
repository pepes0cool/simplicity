import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/services/notification_center_service.dart';

class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onChanged;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onChanged,
  });

  static const _activeColor = AppColors.primary;
  static const _inactiveColor = Colors.white70;

  @override
  Widget build(BuildContext context) {
    final items = [
      _NavItemData(asset: Assets.images.home.white.path, label: 'Home'),
      _NavItemData(asset: Assets.images.workout.white.path, label: 'Workouts'),
      _NavItemData(asset: Assets.images.meal.white.path, label: 'Meals'),
      _NavItemData(
        asset: Assets.images.community.white.path,
        label: 'Community',
      ),
      _NavItemData(asset: Assets.images.profile.white.path, label: 'Profile'),
      const _NavItemData(
        icon: Icons.notifications_none_rounded,
        label: 'Inbox',
        isNotification: true,
      ),
    ];

    return ValueListenableBuilder<int>(
      valueListenable: NotificationCenterService.instance.unreadCount,
      builder: (context, unreadCount, child) {
        return SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final showActiveLabel = constraints.maxWidth >= 430;

              return Container(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.88),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(AppRadii.xxxl),
                    topRight: Radius.circular(AppRadii.xxxl),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.4),
                      blurRadius: 16,
                      offset: const Offset(0, -2),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                  child: Row(
                    children: [
                      for (var i = 0; i < items.length; i++)
                        Expanded(
                          child: _NavItem(
                            data: items[i],
                            isSelected: currentIndex == i,
                            showLabel: showActiveLabel && currentIndex == i,
                            unreadCount: items[i].isNotification
                                ? unreadCount
                                : 0,
                            onTap: () => onChanged(i),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _NavItemData {
  final String? asset;
  final IconData? icon;
  final String label;
  final bool isNotification;

  const _NavItemData({
    this.asset,
    this.icon,
    required this.label,
    this.isNotification = false,
  });
}

class _NavItem extends StatelessWidget {
  final _NavItemData data;
  final bool isSelected;
  final bool showLabel;
  final int unreadCount;
  final VoidCallback onTap;

  const _NavItem({
    required this.data,
    required this.isSelected,
    required this.showLabel,
    required this.unreadCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected
        ? AppBottomNav._activeColor
        : AppBottomNav._inactiveColor;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.r18),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            height: 52,
            padding: EdgeInsets.symmetric(
              horizontal: showLabel ? 10 : 0,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppBottomNav._activeColor.withValues(alpha: 0.14)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadii.r18),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (data.asset != null)
                      SvgPicture.asset(
                        data.asset!,
                        width: 24,
                        height: 24,
                        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                      )
                    else
                      Icon(data.icon, size: 24, color: color),
                    if (unreadCount > 0)
                      Positioned(
                        right: -6,
                        top: -4,
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 15,
                            minHeight: 15,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.black, width: 1),
                          ),
                          child: Center(
                            child: Text(
                              unreadCount > 99 ? '99+' : '$unreadCount',
                              style: const TextStyle(
                                fontFamily: 'Barlow',
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                if (showLabel) ...[
                  const SizedBox(width: AppSpacing.xs),
                  Flexible(
                    child: Text(
                      data.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
