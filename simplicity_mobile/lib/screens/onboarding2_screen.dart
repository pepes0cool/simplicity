import 'package:flutter/material.dart';
import 'package:simplicity_mobile/screens/signup_screen.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';

class Onboarding2Screen extends StatelessWidget {
  const Onboarding2Screen({super.key});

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
              Color(0xFFB3001F),
              Color(0xFF0A0A0A),
            ],
            stops: [0.0, 0.72],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final double baseWidth = constraints.maxWidth;
                final double narrowWidth = baseWidth * 0.78;
                final double wideWidth = baseWidth * 0.9;

                return Column(
                  children: [
                    const SizedBox(height: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _OnboardingImage(
                            assetPath: 'assets/images/1_onboarding_2.png',
                            width: narrowWidth,
                            height: 110,
                          ),
                          const SizedBox(height: 14),
                          _OnboardingImage(
                            assetPath: 'assets/images/2_onboarding_2.png',
                            width: wideWidth,
                            height: 130,
                          ),
                          const SizedBox(height: 14),
                          _OnboardingImage(
                            assetPath: 'assets/images/3_onboarding_2.png',
                            width: narrowWidth,
                            height: 110,
                          ),
                  const SizedBox(height: 26),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'WORKOUT THAT GET BETTER AS YOU DO',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        height: 1.5,
                        letterSpacing: 0,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      'Reach your goals at home or at the gym with over 175+ programs designed for results.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'FS PF BeauSans Pro',
                        fontSize: 16,
                        fontWeight: FontWeight.w400,
                        height: 1.5,
                        letterSpacing: 0,
                        color: Color(0xFFA5A5A5),
                      ),
                    ),
                  ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        Navigator.of(context).push(
                          softFadeSlideRoute(
                            const SignupScreen(),
                            begin: const Offset(0, 0.05),
                          ),
                        );
                      },
                      child: Container(
                        height: 52,
                        margin: const EdgeInsets.only(bottom: 24),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFFFF3366),
                              Color(0xFFDD0426),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFDD0426).withValues(alpha: 0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Center(
                          child: Text(
                            'Get started',
                            style: TextStyle(
                              fontFamily: 'Barlow',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _OnboardingImage extends StatelessWidget {
  final String assetPath;
  final double width;
  final double height;

  const _OnboardingImage({
    required this.assetPath,
    required this.width,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 14,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.asset(
            assetPath,
            fit: BoxFit.cover,
            alignment: Alignment.center,
            errorBuilder: (context, error, stackTrace) =>
                Container(color: Colors.grey[300]),
          ),
        ),
      ),
    );
  }
}
