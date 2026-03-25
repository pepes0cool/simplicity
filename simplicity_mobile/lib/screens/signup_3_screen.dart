import 'package:flutter/material.dart';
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
      gradientColors: [
        Color(0xFFFF4E50),
        Color(0xFF240000),
      ],
    ),
    _ActivityLevel(
      title: 'Very active',
      description: 'Frequent physical activity',
      asset: Assets.images.a2Signup3,
      gradientColors: [
        Color(0xFFFF7038),
        Color(0xFF1E0A0A),
      ],
    ),
    _ActivityLevel(
      title: 'Moderately active',
      description: 'Regular workouts with desk time',
      asset: Assets.images.a3Signup3,
      gradientColors: [
        Color(0xFFFFA533),
        Color(0xFF1A0C05),
      ],
    ),
    _ActivityLevel(
      title: 'Taking it easy',
      description: 'Light movement or recovery days',
      asset: Assets.images.a4Signup3,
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
    _selectedIndex =
        _indexFromActiveType(context.read<SignupCubit>().state.data.activeType);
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

        if (state.requestOtpStatus == SignupRequestOtpStatus.success) {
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

        if (state.googleSignupStatus == SignupGoogleStatus.success) {
          Navigator.of(context).pushAndRemoveUntil(
            softFadeSlideRoute(const DashboardScreen(initialIndex: 0)),
            (route) => false,
          );
          return;
        }

        if (state.requestOtpStatus == SignupRequestOtpStatus.failure &&
            state.message != null) {
          await showErrorPopup(
            context,
            title: 'Could not send code',
            message: state.message!,
          );
          return;
        }

        if (state.googleSignupStatus == SignupGoogleStatus.failure &&
            state.message != null) {
          await showErrorPopup(
            context,
            title: 'Google sign-up failed',
            message: state.message!,
          );
        }
      },
      child: Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(color: Color(0xFF121213)),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _buildTopRow(context),
                          const SizedBox(height: 28),
                          _buildHeaderSection(),
                          const SizedBox(height: 20),
                          ...List.generate(
                            _levels.length,
                            (index) => Padding(
                              padding: EdgeInsets.only(
                                bottom: index == _levels.length - 1 ? 0 : 12,
                              ),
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
        Text(
          'ACTIVITY LEVEL',
          style: _bigTitleStyle,
        ),
        SizedBox(height: 10),
        Text(
          'How often do you train? Let’s find your perfect level.',
          style: _smallTextStyle,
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
        SignupProgressBar(
          progress:
              context.read<SignupCubit>().state.isGoogleFlow ? 1.0 : 3 / 4,
        ),
        const Spacer(),
        const SizedBox(width: 22),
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
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    level.title,
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    level.description,
                    style: const TextStyle(
                      fontFamily: 'Barlow',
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
    return BlocBuilder<SignupCubit, SignupState>(
      buildWhen: (previous, current) =>
          previous.requestOtpStatus != current.requestOtpStatus ||
          previous.googleSignupStatus != current.googleSignupStatus ||
          previous.mode != current.mode,
      builder: (context, state) {
        final isLoading = state.isRequestingOtp || state.isCompletingGoogleSignup;

        return GestureDetector(
          onTap: isLoading ? null : _handleNext,
          child: Container(
            height: 52,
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
                      state.isGoogleFlow ? 'Complete sign up' : 'Continue',
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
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

const TextStyle _bigTitleStyle = TextStyle(
  fontFamily: 'Barlow',
  fontWeight: FontWeight.w900,
  fontSize: 32,
  height: 1.5,
  letterSpacing: 0,
  color: Colors.white,
);

const TextStyle _smallTextStyle = TextStyle(
  fontFamily: 'FS PF BeauSans Pro',
  fontWeight: FontWeight.w400,
  fontSize: 16,
  height: 1.5,
  letterSpacing: 0,
  color: Color(0xFFA5A5A5),
);
