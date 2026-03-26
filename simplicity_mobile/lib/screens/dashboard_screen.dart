import 'package:flutter/material.dart';
import 'package:simplicity_mobile/screens/workout_screen.dart';
import 'package:simplicity_mobile/screens/meal_screen.dart';
import 'package:simplicity_mobile/screens/home_screen.dart';
import 'package:simplicity_mobile/screens/profile_screen.dart';
import 'package:simplicity_mobile/utils/status_bar_helper.dart';
import 'package:simplicity_mobile/widgets/app_bottom_nav.dart';

class DashboardScreen extends StatefulWidget {
  final int initialIndex;
  static final ValueNotifier<int?> _requestedTabIndex = ValueNotifier<int?>(
    null,
  );

  const DashboardScreen({super.key, this.initialIndex = 0});

  static void switchToExistingTab(BuildContext context, int index) {
    _requestedTabIndex.value = index;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.popUntil((route) => route.isFirst);
    }
  }

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final List<_NavDestination> _destinations;
  late final List<Widget?> _pages;

  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    StatusBarHelper.show();
    _destinations = [
      _NavDestination(
        label: 'Home',
        headerTitle: 'DASHBOARD',
        builder: (context) => HomeScreen(onOpenMeals: () => _switchToTab(2)),
        showHeader: false,
      ),
      _NavDestination(
        label: 'Workouts',
        headerTitle: 'WORKOUT LIST',
        builder: (context) => const WorkoutScreen(),
        showHeader: false,
      ),
      _NavDestination(
        label: 'Meal plans',
        headerTitle: 'MEAL PLANS',
        builder: (context) => const MealScreen(),
      ),
      _NavDestination(
        label: 'Community',
        headerTitle: 'COMMUNITY',
        builder: (context) => const _PlaceholderTab(label: 'Community'),
      ),
      _NavDestination(
        label: 'Profile',
        headerTitle: 'PROFILE',
        builder: (context) => const ProfileScreen(),
        showHeader: false,
      ),
    ];
    _currentIndex = widget.initialIndex.clamp(0, _destinations.length - 1);
    _pages = List<Widget?>.filled(_destinations.length, null, growable: false);
    _pages[_currentIndex] = _buildPage(_currentIndex);
    DashboardScreen._requestedTabIndex.addListener(_handleRequestedTabChange);
  }

  @override
  void dispose() {
    DashboardScreen._requestedTabIndex.removeListener(
      _handleRequestedTabChange,
    );
    super.dispose();
  }

  void _handleRequestedTabChange() {
    final requestedIndex = DashboardScreen._requestedTabIndex.value;
    if (requestedIndex == null) return;

    final nextIndex = requestedIndex.clamp(0, _destinations.length - 1);
    DashboardScreen._requestedTabIndex.value = null;

    _switchToTab(nextIndex);
  }

  void _switchToTab(int index) {
    if (!mounted || _currentIndex == index) return;
    setState(() {
      _currentIndex = index;
      _pages[index] ??= _buildPage(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E0F11),
      body: IndexedStack(
        index: _currentIndex,
        children: List<Widget>.generate(
          _destinations.length,
          (index) => _pageFor(index),
          growable: false,
        ),
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: _currentIndex,
        onChanged: (index) {
          setState(() {
            _currentIndex = index;
            _pages[index] ??= _buildPage(index);
          });
        },
      ),
    );
  }

  Widget _pageFor(int index) {
    return _pages[index] ?? const SizedBox.shrink();
  }

  Widget _buildPage(int index) {
    final destination = _destinations[index];
    if (!destination.showHeader) {
      return destination.builder(context);
    }
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
            child: Center(
              child: Text(
                destination.headerTitle,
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
          Expanded(child: destination.builder(context)),
        ],
      ),
    );
  }
}

class _NavDestination {
  final String label;
  final String headerTitle;
  final WidgetBuilder builder;
  final bool showHeader;

  const _NavDestination({
    required this.label,
    required this.headerTitle,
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
