import 'package:flutter/material.dart';
import 'package:simplicity_mobile/utils/status_bar_helper.dart';
import 'package:simplicity_mobile/screens/signup_4_screen.dart';
import 'package:simplicity_mobile/widgets/signup_progress_bar.dart';
import 'package:simplicity_mobile/models/signup_data.dart';

class Signup3Screen extends StatefulWidget {
  final SignupData signupData;

  const Signup3Screen({super.key, required this.signupData});

  @override
  State<Signup3Screen> createState() => _Signup3ScreenState();
}

class _Signup3ScreenState extends State<Signup3Screen> {
  final List<_ActivityLevel> _levels = const [
    _ActivityLevel(
      title: 'Elite active',
      description: 'Intense daily training or athletics',
      assetPath: 'assets/images/1_signup_3.png',
      gradientColors: [
        Color(0xFFFF4E50),
        Color(0xFF240000),
      ],
    ),
    _ActivityLevel(
      title: 'Very active',
      description: 'Frequent physical activity',
      assetPath: 'assets/images/2_signup_3.png',
      gradientColors: [
        Color(0xFFFF7038),
        Color(0xFF1E0A0A),
      ],
    ),
    _ActivityLevel(
      title: 'Moderately active',
      description: 'Regular workouts with desk time',
      assetPath: 'assets/images/3_signup_3.png',
      gradientColors: [
        Color(0xFFFFA533),
        Color(0xFF1A0C05),
      ],
    ),
    _ActivityLevel(
      title: 'Taking it easy',
      description: 'Light movement or recovery days',
      assetPath: 'assets/images/4_signup_3.png',
      gradientColors: [
        Color(0xFFFFC857),
        Color(0xFF1A1003),
      ],
    ),
  ];

  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    StatusBarHelper.showTransparentForDuration();
    _selectedIndex = _indexFromActiveType(widget.signupData.activeType);
  }

  @override
  void dispose() {
    StatusBarHelper.show();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF4B0000),
              Color(0xFF000000),
            ],
            stops: [0.0, 0.7],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 120),
                _buildHeaderSection(),
                const SizedBox(height: 24),
                _buildProgressIndicator(),
                const SizedBox(height: 24),
                ...List.generate(
                  _levels.length,
                  (index) => Padding(
                    padding: EdgeInsets.only(bottom: index == _levels.length - 1 ? 0 : 12),
                    child: _buildActivityTile(
                      level: _levels[index],
                      isSelected: _selectedIndex == index,
                      onTap: () => setState(() => _selectedIndex = index),
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                _buildActionButtons(),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: const [
        Text(
          'ACTIVITY LEVEL',
          style: TextStyle(
            fontFamily: 'BebasNeue',
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        SizedBox(height: 10),
        Text(
          'How often do you train? Let’s find your perfect level.',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: Colors.white,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildProgressIndicator() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: const [
        Text(
          '3/3',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: Colors.white,
            height: 1.5,
          ),
        ),
        SizedBox(height: 8),
        SignupProgressBar(progress: 1),
      ],
    );
  }

  Widget _buildActivityTile({
    required _ActivityLevel level,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? const Color(0xFFDD0426) : const Color(0xFF454C53),
            width: 1.5,
          ),
          gradient: isSelected
              ? LinearGradient(
                  colors: level.gradientColors,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: isSelected ? null : const Color(0xFF0E0F11),
        ),
        child: Row(
          children: [
            Container(
              height: 48,
              width: 48,
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Image.asset(
                  level.assetPath,
                  width: 40,
                  height: 40,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    level.title,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    level.description,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButtons() {
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFF454C53),
                borderRadius: BorderRadius.circular(5),
              ),
              child: const Center(
                child: Text(
                  'Back',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: GestureDetector(
            onTap: _handleNext,
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFDD0426),
                borderRadius: BorderRadius.circular(5),
              ),
              child: const Center(
                child: Text(
                  'Next',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _handleNext() {
    final updated = widget.signupData
        .copyWith(activeType: activeTypeFromIndex(_selectedIndex));
    Navigator.of(context)
        .push(_createSlideRoute(Signup4Screen(signupData: updated)));
  }

  int _indexFromActiveType(String? activeType) {
    switch (activeType) {
      case 'MODERATELY ACTIVE':
        return 1;
      case 'LIGHTLY ACTIVE':
        return 2;
      case 'NOT VERY ACTIVE':
        return 3;
      case 'VERY_ACTIVE':
      default:
        return 0;
    }
  }
}

class _ActivityLevel {
  final String title;
  final String description;
  final String assetPath;
  final List<Color> gradientColors;

  const _ActivityLevel({
    required this.title,
    required this.description,
    required this.assetPath,
    required this.gradientColors,
  });
}

Route _createSlideRoute(Widget page) {
  return PageRouteBuilder(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved =
          CurvedAnimation(parent: animation, curve: Curves.easeInOut);
      final offsetAnimation =
          Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero).animate(curved);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(position: offsetAnimation, child: child),
      );
    },
    transitionDuration: const Duration(milliseconds: 350),
  );
}
