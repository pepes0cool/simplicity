import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simplicity_mobile/bloc/signin/signin_cubit.dart';
import 'package:simplicity_mobile/bloc/signup/signup_cubit.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/models/signup_data.dart';
import 'package:simplicity_mobile/screens/dashboard_screen.dart';
import 'package:simplicity_mobile/screens/signup_screen.dart';
import 'package:simplicity_mobile/screens/signup_2_screen.dart';
import 'package:simplicity_mobile/services/ai_personalization_service.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/services/google_auth_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_gradients.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:simplicity_mobile/utils/error_popup.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/utils/status_bar_helper.dart';
import 'package:simplicity_mobile/widgets/animated_input_field.dart';

class SigninScreen extends StatefulWidget {
  const SigninScreen({super.key});

  @override
  State<SigninScreen> createState() => _SigninScreenState();
}

class _SigninScreenState extends State<SigninScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isPasswordVisible = false;
  bool _isGoogleLoading = false;
  bool _rememberSession = true;

  @override
  void initState() {
    super.initState();
    StatusBarHelper.showTransparentForDuration();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    StatusBarHelper.show();
    super.dispose();
  }

  Future<void> _handleGoogleAuth() async {
    if (_isGoogleLoading) return;
    setState(() => _isGoogleLoading = true);
    final result = await GoogleAuthService.authenticate();
    if (!mounted) return;

    switch (result) {
      case GoogleAuthExistingUserResult():
        ApiService.setAuthSession(
          accessToken: result.token,
          refreshToken: result.refreshToken,
          rememberSession: _rememberSession,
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
        setState(() => _isGoogleLoading = false);
        Navigator.of(context).pushAndRemoveUntil(
          softFadeSlideRoute(const DashboardScreen(initialIndex: 0)),
          (route) => false,
        );
      case GoogleAuthNewUserResult():
        setState(() => _isGoogleLoading = false);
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
        setState(() => _isGoogleLoading = false);
        await showErrorPopup(
          context,
          title: 'Google authentication failed',
          message: result.message,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SigninCubit(),
      child: BlocListener<SigninCubit, SigninState>(
        listener: _handleState,
        child: Scaffold(
          body: Container(
            color: AppColors.scaffold,
            child: SafeArea(
              child: Column(
                children: [
                  _buildHeader(context),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: constraints.maxHeight,
                            ),
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _buildHero(),
                                    const SizedBox(height: AppSpacing.s28),
                                    _buildForm(),
                                    const SizedBox(height: AppSpacing.s28),
                                    _buildDivider(),
                                    const SizedBox(height: AppSpacing.md),
                                    _buildSocialButtons(),
                                    const SizedBox(height: AppSpacing.xl),
                                    _buildSignUpPrompt(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        20,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: const Icon(Icons.arrow_back, color: Colors.white, size: 24),
        ),
      ),
    );
  }

  Widget _buildHero() {
    return Column(
      children: [
        const Text(
          'WELCOME BACK',
          textAlign: TextAlign.center,
          style: AppTextStyles.authHeroTitle,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Log in to continue your progress, track your goals, and stay consistent on your journey to a stronger, healthier you.',
          textAlign: TextAlign.center,
          style: AppTextStyles.authBody,
        ),
      ],
    );
  }

  Widget _buildForm() {
    return Builder(
      builder: (innerContext) {
        return Column(
          children: [
            BlocBuilder<SigninCubit, SigninState>(
              buildWhen: (p, c) => p.emailError != c.emailError,
              builder: (context, state) {
                return AnimatedInputField(
                  controller: _emailController,
                  label: 'Email',
                  keyboardType: TextInputType.emailAddress,
                  errorText: state.emailError,
                  inputFormatters: [
                    FilteringTextInputFormatter.deny(RegExp(r'\s')),
                  ],
                  onChanged: (_) {
                    if (state.emailError != null) {
                      context.read<SigninCubit>().clearEmailError();
                    }
                  },
                );
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            BlocBuilder<SigninCubit, SigninState>(
              buildWhen: (p, c) => p.passwordError != c.passwordError,
              builder: (context, state) {
                return AnimatedInputField(
                  controller: _passwordController,
                  label: 'Password',
                  obscureText: !_isPasswordVisible,
                  errorText: state.passwordError,
                  suffix: GestureDetector(
                    onTap: () {
                      setState(() {
                        _isPasswordVisible = !_isPasswordVisible;
                      });
                    },
                    child: Icon(
                      _isPasswordVisible
                          ? Icons.visibility
                          : Icons.visibility_off,
                      color: const Color(0xFF9EA4AA),
                    ),
                  ),
                  onChanged: (_) {
                    if (state.passwordError != null) {
                      context.read<SigninCubit>().clearPasswordError();
                    }
                  },
                );
              },
            ),
            const SizedBox(height: AppSpacing.md),
            _buildRememberMe(),
            const SizedBox(height: AppSpacing.xl),
            _buildPrimaryAction(innerContext),
          ],
        );
      },
    );
  }

  Widget _buildRememberMe() {
    return Row(
      children: [
        GestureDetector(
          onTap: () {
            setState(() => _rememberSession = !_rememberSession);
          },
          child: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: _rememberSession ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: _rememberSession
                    ? AppColors.primary
                    : AppColors.borderStrong,
                width: 1.4,
              ),
            ),
            child: _rememberSession
                ? const Icon(Icons.check, size: 14, color: Colors.white)
                : null,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: GestureDetector(
            onTap: () {
              setState(() => _rememberSession = !_rememberSession);
            },
            child: Text(
              'Nhớ đăng nhập',
              style: AppTextStyles.body.copyWith(color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPrimaryAction(BuildContext blocContext) {
    return BlocBuilder<SigninCubit, SigninState>(
      buildWhen: (previous, current) => previous.status != current.status,
      builder: (context, state) {
        final isLoading = state.status == SigninStatus.loading;
        final isDisabled = isLoading || _isGoogleLoading;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            IntrinsicWidth(
              child: GestureDetector(
                onTap: isDisabled
                    ? null
                    : () {
                        blocContext.read<SigninCubit>().signIn(
                          _emailController.text.trim(),
                          _passwordController.text.trim(),
                          rememberSession: _rememberSession,
                        );
                      },
                child: Opacity(
                  opacity: isDisabled ? 0.7 : 1,
                  child: Container(
                    height: 48,
                    constraints: const BoxConstraints(
                      minWidth: 140,
                      maxWidth: 180,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s28,
                    ),
                    decoration: BoxDecoration(
                      gradient: AppGradients.primaryButton,
                      borderRadius: BorderRadius.circular(AppRadii.lg),
                    ),
                    child: Center(
                      child: isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Sign in',
                              style: AppTextStyles.buttonLabelStrong,
                            ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: GestureDetector(
                  onTap: isDisabled ? null : () {},
                  child: Opacity(
                    opacity: isDisabled ? 0.5 : 1,
                    child: const Text(
                      'Forgot password?',
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.link,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDivider() {
    return Row(
      children: [
        const Expanded(child: Divider(color: AppColors.borderStrong)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Text(
            'Or with',
            style: AppTextStyles.caption.copyWith(
              color: const Color(0xFFA5A5A5),
            ),
          ),
        ),
        const Expanded(child: Divider(color: AppColors.borderStrong)),
      ],
    );
  }

  Widget _buildSocialButtons() {
    return BlocBuilder<SigninCubit, SigninState>(
      buildWhen: (previous, current) => previous.status != current.status,
      builder: (context, state) {
        final isSigninLoading = state.status == SigninStatus.loading;

        return Row(
          children: [
            Expanded(
              child: _SocialButton(
                asset: const AssetGenImage('assets/images/google.png'),
                label: 'Google',
                onTap: (_isGoogleLoading || isSigninLoading)
                    ? null
                    : _handleGoogleAuth,
                isLoading: _isGoogleLoading,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSignUpPrompt() {
    return GestureDetector(
      onTap: () {
        if (_isGoogleLoading) return;
        Navigator.of(
          context,
        ).pushReplacement(softFadeSlideRoute(const SignupScreen()));
      },
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            "Don't have an account?",
            style: AppTextStyles.body.copyWith(color: const Color(0xFFA5A5A5)),
          ),
          const SizedBox(width: AppSpacing.xs),
          const Text(
            'Sign up',
            style: TextStyle(
              color: AppColors.primary,
              decoration: TextDecoration.underline,
            ),
          ),
        ],
      ),
    );
  }

  void _handleState(BuildContext context, SigninState state) {
    if (state.status == SigninStatus.failure && state.message != null) {
      showErrorPopup(context, title: 'Sign in failed', message: state.message!);
    }
    if (state.status == SigninStatus.success) {
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        softFadeSlideRoute(const DashboardScreen(initialIndex: 0)),
        (_) => false,
      );
    }
  }
}

class _SocialButton extends StatelessWidget {
  final AssetGenImage asset;
  final String label;
  final VoidCallback? onTap;
  final bool isLoading;

  const _SocialButton({
    required this.asset,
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
          border: Border.all(color: AppColors.borderStrong),
          borderRadius: BorderRadius.circular(AppRadii.xs),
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
              asset.image(width: 24, height: 24, fit: BoxFit.contain),
              const SizedBox(width: AppSpacing.s10),
              Text(label, style: AppTextStyles.buttonLabel),
            ],
          ],
        ),
      ),
    );
  }
}
