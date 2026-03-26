import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';

class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onChanged;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onChanged,
  });

  static const _activeColor = Color(0xFFDD0426);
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
    ];

    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showActiveLabel = constraints.maxWidth >= 430;

          return Container(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.88),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(24),
                topRight: Radius.circular(24),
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
  }
}

class _NavItemData {
  final String asset;
  final String label;

  const _NavItemData({required this.asset, required this.label});
}

class _NavItem extends StatelessWidget {
  final _NavItemData data;
  final bool isSelected;
  final bool showLabel;
  final VoidCallback onTap;

  const _NavItem({
    required this.data,
    required this.isSelected,
    required this.showLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected
        ? AppBottomNav._activeColor
        : AppBottomNav._inactiveColor;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            height: 52,
            padding: EdgeInsets.symmetric(
              horizontal: showLabel ? 10 : 0,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppBottomNav._activeColor.withValues(alpha: 0.14)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SvgPicture.asset(
                  data.asset,
                  width: 24,
                  height: 24,
                  colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                ),
                if (showLabel) ...[
                  const SizedBox(width: 8),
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
