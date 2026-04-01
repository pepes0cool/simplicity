import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';

class SignupProgressBar extends StatelessWidget {
  final double progress;
  final double height;
  final Color backgroundColor;
  final Color fillColor;
  final int steps;

  const SignupProgressBar({
    super.key,
    required this.progress,
    this.height = 8,
    this.backgroundColor = const Color(0xFF2F3035),
    this.fillColor = AppColors.primary,
    this.steps = 3,
  });

  @override
  Widget build(BuildContext context) {
    final int totalSteps = steps.clamp(1, 10);
    final int activeSteps = (progress.clamp(0.0, 1.0) * totalSteps)
        .ceil()
        .clamp(0, totalSteps);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(totalSteps, (index) {
        final bool isActive = index < activeSteps;
        return Padding(
          padding: EdgeInsets.only(right: index == totalSteps - 1 ? 0 : 10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            width: 36,
            height: height,
            decoration: BoxDecoration(
              color: isActive ? fillColor : backgroundColor,
              borderRadius: BorderRadius.circular(height * 1.5),
            ),
          ),
        );
      }),
    );
  }
}
