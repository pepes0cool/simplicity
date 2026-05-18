import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_gradients.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simplicity_mobile/bloc/signup/signup_cubit.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/models/signup_data.dart';
import 'package:simplicity_mobile/screens/dashboard_screen.dart';
import 'package:simplicity_mobile/screens/otp_verification_screen.dart';
import 'package:simplicity_mobile/utils/error_popup.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/utils/status_bar_helper.dart';
import 'package:simplicity_mobile/widgets/signup_progress_bar.dart';

class Signup3Screen extends StatefulWidget {
  const Signup3Screen({super.key});

  @override
  State<Signup3Screen> createState() => _Signup3ScreenState();
}

class _Signup3ScreenState extends State<Signup3Screen> {
  final List<_ActivityLevel> _levels = [
    _ActivityLevel(
      title: 'Elite active',
      description: 'Intense daily training or athletics',
      asset: Assets.images.a1Signup3,
      gradientColors: [Color(0xFFFF4E50), Color(0xFF240000)],
    ),
    _ActivityLevel(
      title: 'Very active',
      description: 'Frequent physical activity',
      asset: Assets.images.a2Signup3,
      gradientColors: [Color(0xFFFF7038), Color(0xFF1E0A0A)],
    ),
    _ActivityLevel(
      title: 'Moderately active',
      description: 'Regular workouts with desk time',
      asset: Assets.images.a3Signup3,
      gradientColors: [Color(0xFFFFA533), Color(0xFF1A0C05)],
    ),
    _ActivityLevel(
      title: 'Taking it easy',
      description: 'Light movement or recovery days',
      asset: Assets.images.a4Signup3,
      gradientColors: [Color(0xFFFFC857), Color(0xFF1A1003)],
    ),
  ];

  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    StatusBarHelper.showTransparentForDuration();
    _selectedIndex = _indexFromActiveType(
      context.read<SignupCubit>().state.data.activeType,
    );
  }

  @override
  void dispose() {
    StatusBarHelper.show();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SignupCubit, SignupState>(
      listenWhen: (previous, current) =>
          previous.requestOtpStatus != current.requestOtpStatus ||
          previous.googleSignupStatus != current.googleSignupStatus,
      listener: (context, state) async {
        if (!mounted) return;

        if (!state.isGoogleFlow &&
            state.requestOtpStatus == SignupRequestOtpStatus.success) {
          Navigator.of(context).push(
            softFadeSlideRoute(
              BlocProvider.value(
                value: context.read<SignupCubit>(),
                child: const OtpVerificationScreen(),
              ),
            ),
          );
          return;
        }

        if (!state.isGoogleFlow &&
            state.requestOtpStatus == SignupRequestOtpStatus.failure &&
            state.message != null) {
          await showErrorPopup(
            context,
            title: 'Could not send code',
            message: state.message!,
          );
          return;
        }

        if (state.isGoogleFlow &&
            state.googleSignupStatus == SignupGoogleStatus.success) {
          Navigator.of(context).pushAndRemoveUntil(
            softFadeSlideRoute(const DashboardScreen(initialIndex: 0)),
            (route) => false,
          );
          return;
        }

        if (state.isGoogleFlow &&
            state.googleSignupStatus == SignupGoogleStatus.failure &&
            state.message != null) {
          await showErrorPopup(
            context,
            title: 'Google sign-up failed',
            message: state.message!,
          );
          return;
        }
      },
      child: Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(color: AppColors.scaffold),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _buildTopRow(context),
                          const SizedBox(height: AppSpacing.s28),
                          _buildHeaderSection(),
                          const SizedBox(height: AppSpacing.lg),
                          ...List.generate(
                            _levels.length,
                            (index) => Padding(
                              padding: EdgeInsets.only(
                                bottom: index == _levels.length - 1 ? 0 : 12,
                              ),
                              child: _buildActivityTile(
                                level: _levels[index],
                                isSelected: _selectedIndex == index,
                                onTap: () =>
                                    setState(() => _selectedIndex = index),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xxl),
                          _buildActionButtons(),
                          const SizedBox(height: AppSpacing.lg),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: const [
        Text('ACTIVITY LEVEL', style: AppTextStyles.authHeroTitle),
        SizedBox(height: AppSpacing.s10),
        Text(
          'How often do you train? Let’s find your perfect level.',
          style: AppTextStyles.authBody,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildTopRow(BuildContext context) {
    return Row(
      children: [
        GestureDetector(
          onTap: () => Navigator.pop(context),
          child: const Icon(Icons.arrow_back, color: Colors.white, size: 22),
        ),
        const Spacer(),
        SignupProgressBar(progress: 3 / 4),
        const Spacer(),
        const SizedBox(width: AppSpacing.s22),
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
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.borderStrong,
            width: 1.5,
          ),
          gradient: isSelected
              ? LinearGradient(
                  colors: level.gradientColors,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: isSelected ? null : AppColors.inputBackground,
        ),
        child: Row(
          children: [
            SizedBox(
              height: 48,
              width: 48,
              child: Center(
                child: level.asset.svg(
                  width: 40,
                  height: 40,
                  colorFilter: const ColorFilter.mode(
                    Colors.white,
                    BlendMode.srcIn,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(level.title, style: AppTextStyles.sectionTitle),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    level.description,
                    style: AppTextStyles.body.copyWith(
                      color: AppColors.textSecondary,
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
    return BlocBuilder<SignupCubit, SignupState>(
      buildWhen: (previous, current) =>
          previous.requestOtpStatus != current.requestOtpStatus ||
          previous.googleSignupStatus != current.googleSignupStatus ||
          previous.mode != current.mode,
      builder: (context, state) {
        final isLoading = state.isGoogleFlow
            ? state.isCompletingGoogleSignup
            : state.isRequestingOtp;

        return GestureDetector(
          onTap: isLoading ? null : _handleNext,
          child: Container(
            height: 52,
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
            child: Center(
              child: isLoading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      state.isGoogleFlow
                          ? 'Complete sign up'
                          : 'Send verification code',
                      style: AppTextStyles.buttonLabel,
                    ),
            ),
          ),
        );
      },
    );
  }

  void _handleNext() {
    final cubit = context.read<SignupCubit>();
    cubit.setActiveType(activeTypeFromIndex(_selectedIndex));
    if (cubit.state.isGoogleFlow) {
      cubit.completeGoogleSignup();
      return;
    }
    cubit.requestSignupOtp();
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
  final SvgGenImage asset;
  final List<Color> gradientColors;

  const _ActivityLevel({
    required this.title,
    required this.description,
    required this.asset,
    required this.gradientColors,
  });
}
