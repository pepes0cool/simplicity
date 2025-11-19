import 'package:flutter/material.dart';

class SignupProgressBar extends StatelessWidget {
  final double progress;
  final double height;
  final Color backgroundColor;
  final Color fillColor;

  const SignupProgressBar({
    super.key,
    required this.progress,
    this.height = 10,
    this.backgroundColor = const Color(0xFF454C53),
    this.fillColor = const Color(0xFFDD0426),
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.0, end: progress.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 600),
          builder: (context, value, child) {
            return Stack(
              children: [
                Container(
                  height: height,
                  width: constraints.maxWidth,
                  decoration: BoxDecoration(
                    color: backgroundColor,
                    borderRadius: BorderRadius.circular(height),
                  ),
                ),
                Container(
                  height: height,
                  width: constraints.maxWidth * value,
                  decoration: BoxDecoration(
                    color: fillColor,
                    borderRadius: BorderRadius.circular(height),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
