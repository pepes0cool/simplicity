import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_gradients.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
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
          gradient: AppGradients.onboardingRedToBlack,
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final double baseWidth = constraints.maxWidth;
                final double narrowWidth = baseWidth * 0.78;
                final double wideWidth = baseWidth * 0.9;

                return Column(
                  children: [
                    const SizedBox(height: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _OnboardingImage(
                            assetPath: 'assets/images/1_onboarding_2.png',
                            width: narrowWidth,
                            height: 110,
                          ),
                          const SizedBox(height: AppSpacing.s14),
                          _OnboardingImage(
                            assetPath: 'assets/images/2_onboarding_2.png',
                            width: wideWidth,
                            height: 130,
                          ),
                          const SizedBox(height: AppSpacing.s14),
                          _OnboardingImage(
                            assetPath: 'assets/images/3_onboarding_2.png',
                            width: narrowWidth,
                            height: 110,
                          ),
                          const SizedBox(height: AppSpacing.s26),
                          const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                            ),
                            child: Text(
                              'WORKOUT THAT GET BETTER AS YOU DO',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.authHeroTitle,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: AppSpacing.xl,
                            ),
                            child: Text(
                              'Reach your goals at home or at the gym with over 175+ programs designed for results.',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.authBody,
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
                          gradient: AppGradients.primaryButton,
                          borderRadius: BorderRadius.circular(AppRadii.lg),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Center(
                          child: Text(
                            'Get started',
                            style: AppTextStyles.buttonLabel,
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
          borderRadius: BorderRadius.circular(AppRadii.md),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 14,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.md),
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
