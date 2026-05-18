import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simplicity_mobile/bloc/signup/signup_cubit.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/models/signup_data.dart';
import 'package:simplicity_mobile/screens/dashboard_screen.dart';
import 'package:simplicity_mobile/screens/signin_screen.dart';
import 'package:simplicity_mobile/screens/signup_1_screen.dart';
import 'package:simplicity_mobile/screens/signup_2_screen.dart';
import 'package:simplicity_mobile/services/ai_personalization_service.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/services/google_auth_service.dart';
import 'package:simplicity_mobile/utils/error_popup.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/utils/status_bar_helper.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';

const _backgroundColor = AppColors.scaffold;
const _primaryColor = AppColors.primaryAccent;
const _borderColor = Color(0xFF393939);
const _contentMaxWidth = 358.0;

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  bool _isGoogleLoading = false;

  @override
  void initState() {
    super.initState();
    StatusBarHelper.showTransparentForDuration();
  }

  @override
  void dispose() {
    StatusBarHelper.show();
    super.dispose();
  }

  Future<void> _handleGoogleAuth() async {
    if (_isGoogleLoading) return;
    setState(() => _isGoogleLoading = true);
    final result = await GoogleAuthService.authenticate();
    if (!mounted) return;

    void stopGoogleLoading() {
      if (mounted && _isGoogleLoading) {
        setState(() => _isGoogleLoading = false);
      }
    }

    switch (result) {
      case GoogleAuthExistingUserResult():
        ApiService.setAuthSession(
          accessToken: result.token,
          refreshToken: result.refreshToken,
          rememberSession: true,
        );
        SignupData? profile;
        try {
          profile = await ApiService.fetchUserProfile();
        } catch (_) {
          profile = null;
        }
        if (!mounted) return;
        if (profile != null) {
          AiPersonalizationService.hydrateFromSignup(profile);
        }
        stopGoogleLoading();
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          softFadeSlideRoute(const DashboardScreen(initialIndex: 0)),
          (route) => false,
        );
      case GoogleAuthNewUserResult():
        stopGoogleLoading();
        if (!mounted) return;
        Navigator.of(context).push(
          softFadeSlideRoute(
            BlocProvider(
              create: (_) => SignupCubit.google(
                signupToken: result.signupToken,
                email: result.email,
                firstName: result.firstName,
                lastName: result.lastName,
              ),
              child: const Signup2Screen(),
            ),
          ),
        );
      case GoogleAuthErrorResult():
        stopGoogleLoading();
        await showErrorPopup(
          context,
          title: 'Google authentication failed',
          message: result.message,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        color: _backgroundColor,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final responsiveTopGap = (constraints.maxHeight * 0.16).clamp(
                AppSpacing.s40,
                AppSpacing.s142,
              );

              return SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: _contentMaxWidth,
                        ),
                        child: Column(
                          children: [
                            const SizedBox(height: AppSpacing.sm),
                            _buildHeader(context),
                            SizedBox(height: responsiveTopGap.toDouble()),
                            _buildBody(context),
                            const SizedBox(height: AppSpacing.xl),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return SizedBox(
      height: 24,
      child: Stack(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: const SizedBox(
                width: 24,
                height: 24,
                child: CustomPaint(painter: _BackIconPainter()),
              ),
            ),
          ),
          const Positioned.fill(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
              child: Center(
                child: Text(
                  'CREATE AN ACCOUNT',
                  style: AppTextStyles.headerTitle,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    return Column(
      children: [
        Column(
          children: [
            const Text(
              'START YOUR JOURNEY',
              textAlign: TextAlign.center,
              style: AppTextStyles.authHeroTitle,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Create your account to unlock AI workouts, smart nutrition, and a community that keeps you motivated every day.',
              textAlign: TextAlign.center,
              style: AppTextStyles.authBody.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        GestureDetector(
          onTap: () {
            Navigator.of(context).push(
              softFadeSlideRoute(
                BlocProvider(
                  create: (_) => SignupCubit(),
                  child: const Signup1Screen(),
                ),
              ),
            );
          },
          child: Container(
            width: double.infinity,
            height: 52,
            decoration: BoxDecoration(
              color: _primaryColor,
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: Center(
              child: Text(
                'Get started',
                style: AppTextStyles.bodyMuted.copyWith(
                  color: AppColors.textPrimary,
                  height: 1.3,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        const _DividerLabel(),
        const SizedBox(height: AppSpacing.xl),
        Row(
          children: [
            Expanded(
              child: _SocialButton(
                asset: AssetGenImage('assets/images/google.png'),
                iconWidth: 20,
                iconHeight: 20,
                label: 'Google',
                onTap: _isGoogleLoading ? null : _handleGoogleAuth,
                isLoading: _isGoogleLoading,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        GestureDetector(
          onTap: () {
            Navigator.of(
              context,
            ).push(softFadeSlideRoute(const SigninScreen()));
          },
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Already a member?',
                style: AppTextStyles.bodyMuted.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Sign in',
                style: AppTextStyles.bodyMuted.copyWith(color: _primaryColor),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DividerLabel extends StatelessWidget {
  const _DividerLabel();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 24,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Divider(color: _borderColor, height: 1),
          Container(
            color: _backgroundColor,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: const Text('Or with', style: AppTextStyles.bodyMuted),
          ),
        ],
      ),
    );
  }
}

class _SocialButton extends StatelessWidget {
  final AssetGenImage asset;
  final double iconWidth;
  final double iconHeight;
  final String label;
  final VoidCallback? onTap;
  final bool isLoading;

  const _SocialButton({
    required this.asset,
    required this.iconWidth,
    required this.iconHeight,
    required this.label,
    this.onTap,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          border: Border.all(color: _borderColor),
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            else ...[
              asset.image(
                width: iconWidth,
                height: iconHeight,
                fit: BoxFit.contain,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(label, style: AppTextStyles.bodyMuted),
            ],
          ],
        ),
      ),
    );
  }
}

class _BackIconPainter extends CustomPainter {
  const _BackIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(size.width * 0.62, size.height * 0.25),
      Offset(size.width * 0.38, size.height * 0.5),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * 0.38, size.height * 0.5),
      Offset(size.width * 0.62, size.height * 0.75),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
