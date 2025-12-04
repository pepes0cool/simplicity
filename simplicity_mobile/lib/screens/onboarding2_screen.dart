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
              Color(0xFF8B0000),
              Color(0xFF000000),
            ],
            stops: [0.0, 0.7],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final double smallImageWidth = constraints.maxWidth * 0.75;
              final double largeImageWidth = constraints.maxWidth * 0.9;

              return Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  SizedBox(height: constraints.maxHeight * 0.12),
                  _OnboardingImage(
                    path: 'assets/images/1_onboarding_2.png',
                    width: smallImageWidth,
                    height: 100,
                  ),
                  const SizedBox(height: 16),
                  _OnboardingImage(
                    path: 'assets/images/2_onboarding_2.png',
                    width: largeImageWidth,
                    height: 130,
                  ),
                  const SizedBox(height: 16),
                  _OnboardingImage(
                    path: 'assets/images/3_onboarding_2.png',
                    width: smallImageWidth,
                    height: 100,
                  ),
                  const SizedBox(height: 28),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24.0),
                    child: Text(
                      'WORKOUT THAT GET BETTER AS YOU DO',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'BebasNeue',
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 32.0),
                    child: Text(
                      'Reach your goals at home or in the gym with 175+ programs designed to match your progress.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.5,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: GestureDetector(
                      onTap: () {
                        Navigator.of(context).push(
                          softFadeSlideRoute(
                            const SignupScreen(),
                            begin: const Offset(0, 0.05),
                          ),
                        );
                      },
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: const Color(0xFFDD0426),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: const Center(
                          child: Text(
                            'Get started',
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
                  const SizedBox(height: 32),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _OnboardingImage extends StatelessWidget {
  final String path;
  final double width;
  final double height;

  const _OnboardingImage({
    required this.path,
    required this.width,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: Image.asset(
          path,
          width: width,
          height: height,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              width: width,
              height: height,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(7),
              ),
            );
          },
        ),
      ),
    );
  }
}
