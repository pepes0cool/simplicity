import 'package:flutter/material.dart';

import 'app_colors.dart';

class AppTextStyles {
  AppTextStyles._();

  static const headerTitle = TextStyle(
    fontFamily: 'Barlow',
    fontWeight: FontWeight.w700,
    fontSize: 16,
    height: 1.0,
    color: AppColors.textPrimary,
  );

  static const authHeroTitle = TextStyle(
    fontFamily: 'Barlow',
    fontWeight: FontWeight.w900,
    fontSize: 32,
    height: 1.5,
    letterSpacing: 0,
    color: AppColors.textPrimary,
  );

  static const authBody = TextStyle(
    fontFamily: 'FS PF BeauSans Pro',
    fontWeight: FontWeight.w400,
    fontSize: 16,
    height: 1.5,
    letterSpacing: 0,
    color: Color(0xFFA5A5A5),
  );

  static const buttonLabel = TextStyle(
    fontFamily: 'Barlow',
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  static const buttonLabelStrong = TextStyle(
    fontFamily: 'Barlow',
    fontSize: 15,
    fontWeight: FontWeight.w800,
    color: AppColors.textPrimary,
  );

  static const sectionTitle = TextStyle(
    fontFamily: 'Barlow',
    fontWeight: FontWeight.w700,
    fontSize: 16,
    color: AppColors.textPrimary,
  );

  static const bodyStrong = TextStyle(
    fontFamily: 'Barlow',
    fontWeight: FontWeight.w600,
    fontSize: 14,
    color: AppColors.textPrimary,
  );

  static const body = TextStyle(
    fontFamily: 'Barlow',
    fontWeight: FontWeight.w400,
    fontSize: 14,
    color: AppColors.textPrimary,
  );

  static const bodyMuted = TextStyle(
    fontFamily: 'FS PF BeauSans Pro',
    fontWeight: FontWeight.w400,
    fontSize: 14,
    height: 1.5,
    color: Color(0xFFDEDEDE),
  );

  static const caption = TextStyle(
    fontFamily: 'Barlow',
    fontWeight: FontWeight.w500,
    fontSize: 12,
    color: AppColors.textSecondary,
  );

  static const link = TextStyle(
    fontFamily: 'Barlow',
    fontSize: 14,
    color: AppColors.textPrimary,
    decoration: TextDecoration.underline,
  );
}
