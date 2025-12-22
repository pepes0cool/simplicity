import 'package:flutter/material.dart';
import 'package:simplicity_mobile/screens/workout_screen.dart';
import 'package:simplicity_mobile/screens/meal_screen.dart';
import 'package:simplicity_mobile/screens/home_screen.dart';
import 'package:simplicity_mobile/screens/profile_screen.dart';
import 'package:simplicity_mobile/utils/status_bar_helper.dart';

class DashboardScreen extends StatefulWidget {
  final int initialIndex;

  const DashboardScreen({super.key, this.initialIndex = 0});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final List<_NavDestination> _destinations = [
    _NavDestination(
      label: 'Home',
      headerTitle: 'DASHBOARD',
      activeAsset: 'assets/images/home/red.png',
      inactiveAsset: 'assets/images/home/white.png',
      builder: (context) => const HomeScreen(),
      showHeader: false,
    ),
    _NavDestination(
      label: 'Workouts',
      headerTitle: 'WORKOUT LIST',
      activeAsset: 'assets/images/workout/red.png',
      inactiveAsset: 'assets/images/workout/white.png',
      builder: (context) => const WorkoutScreen(),
    ),
    _NavDestination(
      label: 'Meal plans',
      headerTitle: 'MEAL PLANS',
      activeAsset: 'assets/images/meal/red.png',
      inactiveAsset: 'assets/images/meal/white.png',
      builder: (context) => const MealScreen(),
    ),
    _NavDestination(
      label: 'Community',
      headerTitle: 'COMMUNITY',
      activeAsset: 'assets/images/community/red.png',
      inactiveAsset: 'assets/images/community/white.png',
      builder: (context) => const _PlaceholderTab(label: 'Community'),
    ),
    _NavDestination(
      label: 'Profile',
      headerTitle: 'PROFILE',
      activeAsset: 'assets/images/profile/red.png',
      inactiveAsset: 'assets/images/profile/white.png',
      builder: (context) => const ProfileScreen(),
      showHeader: false,
    ),
  ];

  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    StatusBarHelper.show();
    _currentIndex = widget.initialIndex.clamp(0, _destinations.length - 1);
  }

  @override
  Widget build(BuildContext context) {
    final current = _destinations[_currentIndex];
    final bool showHeader = current.showHeader;
    return Scaffold(
      backgroundColor: const Color(0xFF0E0F11),
      body: showHeader
          ? SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                    child: Center(
                      child: Text(
                        current.headerTitle,
                        style: const TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(child: current.builder(context)),
                ],
              ),
            )
          : current.builder(context),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF141619),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            children: List.generate(_destinations.length, (index) {
              final destination = _destinations[index];
              final isActive = index == _currentIndex;
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _currentIndex = index),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        isActive ? destination.activeAsset : destination.inactiveAsset,
                        width: 26,
                        height: 26,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        destination.label,
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: isActive ? const Color(0xFFDD0426) : Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _NavDestination {
  final String label;
  final String headerTitle;
  final String activeAsset;
  final String inactiveAsset;
  final WidgetBuilder builder;
  final bool showHeader;

  const _NavDestination({
    required this.label,
    required this.headerTitle,
    required this.activeAsset,
    required this.inactiveAsset,
    required this.builder,
    this.showHeader = true,
  });
}

class _PlaceholderTab extends StatelessWidget {
  final String label;

  const _PlaceholderTab({required this.label});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        'Coming soon: $label',
        style: const TextStyle(
          fontFamily: 'Barlow',
          fontSize: 16,
          fontWeight: FontWeight.w400,
          color: Color(0xFF9EA4AA),
        ),
      ),
    );
  }
}
