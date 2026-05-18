import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simplicity_mobile/bloc/signin/signin_cubit.dart';
import 'package:simplicity_mobile/bloc/signup/signup_cubit.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/models/signup_data.dart';
import 'package:simplicity_mobile/screens/dashboard_screen.dart';
import 'package:simplicity_mobile/screens/onboarding2_screen.dart';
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
  final FocusNode _emailFocusNode = FocusNode();
  final FocusNode _passwordFocusNode = FocusNode();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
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
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    StatusBarHelper.show();
    super.dispose();
  }

  void _submitSignIn(BuildContext blocContext) {
    FocusScope.of(context).unfocus();
    blocContext.read<SigninCubit>().signIn(
      _emailController.text.trim(),
      _passwordController.text.trim(),
      rememberSession: _rememberSession,
    );
  }

  void _goBackToOnboarding() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }

    Navigator.of(context).pushReplacement(
      softFadeSlideRoute(
        const Onboarding2Screen(),
        begin: const Offset(0, -0.05),
      ),
    );
  }

  void _showForgotPasswordSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Container(
            margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
            decoration: BoxDecoration(
              color: const Color(0xFF1A1B20),
              borderRadius: BorderRadius.circular(AppRadii.xxl),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.primary.withValues(alpha: 0.14),
                      ),
                      child: const Icon(
                        Icons.lock_reset_rounded,
                        color: AppColors.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Reset your password',
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.pop(sheetContext),
                      child: const Icon(
                        Icons.close_rounded,
                        color: Colors.white54,
                        size: 22,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  'Password reset from the app is coming soon. In the meantime you can:',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 14,
                    height: 1.45,
                    color: Color(0xFFC6CBD1),
                  ),
                ),
                const SizedBox(height: 14),
                _buildResetOption(
                  icon: Icons.email_outlined,
                  text: 'Email support@simplicity.fit for a reset link',
                ),
                const SizedBox(height: 10),
                _buildResetOption(
                  icon: Icons.g_mobiledata_rounded,
                  text: 'Sign in with Google if your account is linked',
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: TextButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    style: TextButton.styleFrom(
                      backgroundColor: AppColors.primary.withValues(
                        alpha: 0.12,
                      ),
                      foregroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                      ),
                    ),
                    child: const Text(
                      'Got it',
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildResetOption({required IconData icon, required String text}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.primary, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 13,
              height: 1.4,
              color: Colors.white70,
            ),
          ),
        ),
      ],
    );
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
        stopGoogleLoading();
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
          onTap: _goBackToOnboarding,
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
        return Form(
          key: _formKey,
          child: FocusTraversalGroup(
            child: Column(
              children: [
                BlocBuilder<SigninCubit, SigninState>(
                  buildWhen: (p, c) => p.emailError != c.emailError,
                  builder: (context, state) {
                    return AnimatedInputField(
                      controller: _emailController,
                      focusNode: _emailFocusNode,
                      label: 'Email',
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      errorText: state.emailError,
                      inputFormatters: [
                        FilteringTextInputFormatter.deny(RegExp(r'\s')),
                      ],
                      onChanged: (_) {
                        if (state.emailError != null) {
                          context.read<SigninCubit>().clearEmailError();
                        }
                      },
                      onSubmitted: (_) => _passwordFocusNode.requestFocus(),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.lg),
                BlocBuilder<SigninCubit, SigninState>(
                  buildWhen: (p, c) => p.passwordError != c.passwordError,
                  builder: (context, state) {
                    return AnimatedInputField(
                      controller: _passwordController,
                      focusNode: _passwordFocusNode,
                      label: 'Password',
                      textInputAction: TextInputAction.done,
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
                      onSubmitted: (_) => _submitSignIn(innerContext),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                _buildRememberMe(),
                const SizedBox(height: AppSpacing.xl),
                _buildPrimaryAction(innerContext),
              ],
            ),
          ),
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
              'Remember me',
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
                onTap: isDisabled ? null : () => _submitSignIn(blocContext),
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
                  onTap: isDisabled ? null : _showForgotPasswordSheet,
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
