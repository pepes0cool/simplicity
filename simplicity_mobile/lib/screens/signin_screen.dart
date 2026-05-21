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

class ForgotPasswordResult {
  final String email;

  const ForgotPasswordResult({required this.email});
}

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
    final state = blocContext.read<SigninCubit>().state;
    if (state.status == SigninStatus.loading || _isGoogleLoading) return;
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

  Future<void> _showForgotPasswordSheet() async {
    final result = await showModalBottomSheet<ForgotPasswordResult>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      builder: (sheetContext) =>
          ForgotPasswordSheet(initialEmail: _emailController.text.trim()),
    );
    if (!mounted || result == null) return;
    _handleForgotPasswordResult(result);
  }

  @visibleForTesting
  void debugHandleForgotPasswordResult(ForgotPasswordResult result) {
    _handleForgotPasswordResult(result);
  }

  void _handleForgotPasswordResult(ForgotPasswordResult result) {
    _emailController.text = result.email;
    _passwordController.clear();
    if (!mounted) return;
    _passwordFocusNode.requestFocus();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Password reset successfully. Please sign in again.'),
      ),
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
          const Text('Sign up', style: TextStyle(color: AppColors.primary)),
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

enum _ForgotPasswordStep { email, reset }

class ForgotPasswordSheet extends StatefulWidget {
  final String initialEmail;

  const ForgotPasswordSheet({super.key, required this.initialEmail});

  @override
  State<ForgotPasswordSheet> createState() => _ForgotPasswordSheetState();
}

class _ForgotPasswordSheetState extends State<ForgotPasswordSheet> {
  final _emailController = TextEditingController();
  final _otpController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  _ForgotPasswordStep _step = _ForgotPasswordStep.email;
  bool _loading = false;
  bool _passwordVisible = false;
  bool _confirmPasswordVisible = false;
  String? _errorMessage;
  String? _infoMessage;

  @override
  void initState() {
    super.initState();
    _emailController.text = widget.initialEmail;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _otpController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @visibleForTesting
  void debugAdvanceToResetStep(String? infoMessage) {
    setState(() {
      _step = _ForgotPasswordStep.reset;
      _infoMessage = infoMessage;
      _errorMessage = null;
      _loading = false;
    });
  }

  @visibleForTesting
  void debugSetLoading(bool loading) {
    setState(() => _loading = loading);
  }

  void _clearMessages() {
    setState(() {
      _errorMessage = null;
      _infoMessage = null;
    });
  }

  void _changeEmail() {
    if (_loading) return;
    setState(() {
      _step = _ForgotPasswordStep.email;
      _errorMessage = null;
      _infoMessage = null;
      _loading = false;
      _passwordVisible = false;
      _confirmPasswordVisible = false;
      _otpController.clear();
      _passwordController.clear();
      _confirmPasswordController.clear();
    });
  }

  Future<void> _requestCode() async {
    if (_loading) return;
    final email = _emailController.text.trim();
    if (!_emailRegex.hasMatch(email)) {
      setState(() => _errorMessage = 'Enter a valid email address.');
      return;
    }
    setState(() {
      _loading = true;
      _errorMessage = null;
      _infoMessage = null;
    });
    try {
      final message = await ApiService.requestPasswordResetOtp(email: email);
      if (!mounted) return;
      setState(() {
        _step = _ForgotPasswordStep.reset;
        _loading = false;
        _infoMessage =
            message ?? 'If an account exists, a reset code was sent.';
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = friendlyErrorMessage(error);
      });
    }
  }

  Future<void> _resetPassword() async {
    if (_loading) return;
    final email = _emailController.text.trim();
    final otp = _otpController.text.trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;
    String? validationError;
    if (otp.length != 6) {
      validationError = 'Enter the 6-digit code from your email.';
    } else if (password.length < 8) {
      validationError = 'Password must be at least 8 characters.';
    } else if (password != confirmPassword) {
      validationError = 'Passwords do not match.';
    }
    if (validationError != null) {
      setState(() => _errorMessage = validationError);
      return;
    }
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      await ApiService.resetPassword(
        email: email,
        otp: otp,
        newPassword: password,
      );
      if (!mounted) return;
      Navigator.of(context).pop(ForgotPasswordResult(email: email));
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = friendlyErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Container(
          margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1B20),
            borderRadius: BorderRadius.circular(AppRadii.xxl),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                const SizedBox(height: 14),
                Text(
                  _step == _ForgotPasswordStep.email
                      ? 'Enter your email and we will send a 6-digit reset code.'
                      : 'Enter the code from your email and choose a new password.',
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 14,
                    height: 1.45,
                    color: Color(0xFFC6CBD1),
                  ),
                ),
                if (_infoMessage != null) ...[
                  const SizedBox(height: 12),
                  _buildMessage(_infoMessage!, AppColors.primary),
                ],
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  _buildMessage(_errorMessage!, Colors.redAccent),
                ],
                const SizedBox(height: 16),
                if (_step == _ForgotPasswordStep.email)
                  _buildEmailStep()
                else
                  _buildResetStep(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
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
        IconButton(
          tooltip: 'Close password reset',
          onPressed: _loading ? null : () => Navigator.pop(context),
          icon: const Icon(Icons.close_rounded, size: 22),
          color: Colors.white54,
          disabledColor: Colors.white24,
        ),
      ],
    );
  }

  Widget _buildEmailStep() {
    return Column(
      children: [
        TextField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          enabled: !_loading,
          style: const TextStyle(color: Colors.white, fontFamily: 'Barlow'),
          inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
          decoration: _inputDecoration('Email'),
          onChanged: (_) => _clearMessages(),
          onSubmitted: (_) => _loading ? null : _requestCode(),
        ),
        const SizedBox(height: 18),
        _buildActionButton('Send reset code', _requestCode),
      ],
    );
  }

  Widget _buildResetStep() {
    return Column(
      children: [
        TextField(
          controller: _otpController,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          enabled: !_loading,
          maxLength: 6,
          style: const TextStyle(color: Colors.white, fontFamily: 'Barlow'),
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: _inputDecoration(
            '6-digit code',
          ).copyWith(counterText: ''),
          onChanged: (_) => _clearMessages(),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _passwordController,
          obscureText: !_passwordVisible,
          textInputAction: TextInputAction.next,
          enabled: !_loading,
          style: const TextStyle(color: Colors.white, fontFamily: 'Barlow'),
          decoration: _inputDecoration('New password').copyWith(
            suffixIcon: IconButton(
              onPressed: () =>
                  setState(() => _passwordVisible = !_passwordVisible),
              icon: Icon(
                _passwordVisible ? Icons.visibility : Icons.visibility_off,
                color: const Color(0xFF9EA4AA),
              ),
            ),
          ),
          onChanged: (_) => _clearMessages(),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _confirmPasswordController,
          obscureText: !_confirmPasswordVisible,
          textInputAction: TextInputAction.done,
          enabled: !_loading,
          style: const TextStyle(color: Colors.white, fontFamily: 'Barlow'),
          decoration: _inputDecoration('Confirm password').copyWith(
            suffixIcon: IconButton(
              onPressed: () => setState(
                () => _confirmPasswordVisible = !_confirmPasswordVisible,
              ),
              icon: Icon(
                _confirmPasswordVisible
                    ? Icons.visibility
                    : Icons.visibility_off,
                color: const Color(0xFF9EA4AA),
              ),
            ),
          ),
          onChanged: (_) => _clearMessages(),
          onSubmitted: (_) => _loading ? null : _resetPassword(),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            TextButton(
              onPressed: _loading ? null : _requestCode,
              child: const Text('Resend code'),
            ),
            const Spacer(),
            TextButton(
              onPressed: _loading ? null : _changeEmail,
              child: const Text('Change email'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _buildActionButton('Reset password', _resetPassword),
      ],
    );
  }

  Widget _buildActionButton(String label, Future<void> Function() onPressed) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: FilledButton(
        onPressed: _loading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.pill),
          ),
        ),
        child: _loading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(
                label,
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }

  Widget _buildMessage(String message, Color color) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        message,
        style: TextStyle(
          fontFamily: 'Barlow',
          fontSize: 13,
          height: 1.35,
          color: color,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(
        color: Color(0xFF9EA4AA),
        fontFamily: 'Barlow',
      ),
      filled: true,
      fillColor: const Color(0xFF111217),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        borderSide: const BorderSide(color: AppColors.borderStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        borderSide: const BorderSide(color: AppColors.primary),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        borderSide: const BorderSide(color: AppColors.borderStrong),
      ),
    );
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
