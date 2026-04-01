import 'package:flutter/material.dart';

import 'app_colors.dart';

class AppGradients {
  AppGradients._();

  static const primaryButton = LinearGradient(
    colors: [Color(0xFFFF3366), AppColors.primary],
  );

  static const onboardingRedToBlack = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFB3001F), Color(0xFF0A0A0A)],
    stops: [0.0, 0.72],
  );

  static const homeBackground = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF8B0A1D), Color(0xFF2A090E), AppColors.scaffold],
  );
}
