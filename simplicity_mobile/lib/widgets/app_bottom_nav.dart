import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:salomon_bottom_bar/salomon_bottom_bar.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';

class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onChanged;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onChanged,
  });

  Color get _activeColor => const Color(0xFFDD0426);
  Color get _inactiveColor => Colors.white70;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.8),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.4),
            blurRadius: 16,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: SalomonBottomBar(
          currentIndex: currentIndex,
          onTap: onChanged,
          selectedItemColor: _activeColor,
          unselectedItemColor: _inactiveColor,
          items: [
            _item(
              asset: Assets.images.home.white.path,
              label: 'Home',
              selected: currentIndex == 0,
            ),
            _item(
              asset: Assets.images.workout.white.path,
              label: 'Workouts',
              selected: currentIndex == 1,
            ),
            _item(
              asset: Assets.images.meal.white.path,
              label: 'Meal plans',
              selected: currentIndex == 2,
            ),
            _item(
              asset: Assets.images.community.white.path,
              label: 'Community',
              selected: currentIndex == 3,
            ),
            _item(
              asset: Assets.images.profile.white.path,
              label: 'Profile',
              selected: currentIndex == 4,
            ),
          ],
        ),
      ),
    );
  }

  SalomonBottomBarItem _item({
    required String asset,
    required String label,
    required bool selected,
  }) {
    final color = selected ? _activeColor : _inactiveColor;
    return SalomonBottomBarItem(
      icon: SvgPicture.asset(
        asset,
        width: 24,
        height: 24,
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      ),
      title: Text(label),
      selectedColor: _activeColor,
    );
  }
}
