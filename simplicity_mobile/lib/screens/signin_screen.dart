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

  static const TextStyle _heroTitle = TextStyle(
    fontFamily: 'Barlow',
    fontSize: 32,
    fontWeight: FontWeight.w900,
    color: Colors.white,
  );

  static const TextStyle _bodyText = TextStyle(
    fontFamily: 'Barlow',
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.5,
    color: Color(0xFFA5A5A5),
  );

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
        ApiService.setAuthToken(result.token);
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
            color: const Color(0xFF121213),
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
                            constraints:
                                BoxConstraints(minHeight: constraints.maxHeight),
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _buildHero(),
                                    const SizedBox(height: 28),
                                    _buildForm(),
                                    const SizedBox(height: 28),
                                    _buildDivider(),
                                    const SizedBox(height: 16),
                                    _buildSocialButtons(),
                                    const SizedBox(height: 24),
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
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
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
      children: const [
        Text(
          'WELCOME BACK',
          textAlign: TextAlign.center,
          style: _heroTitle,
        ),
        SizedBox(height: 12),
        Text(
          'Log in to continue your progress, track your goals, and stay consistent on your journey to a stronger, healthier you.',
          textAlign: TextAlign.center,
          style: _bodyText,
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
            const SizedBox(height: 20),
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
            const SizedBox(height: 24),
            _buildPrimaryAction(innerContext),
          ],
        );
      },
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
                            );
                      },
                child: Opacity(
                  opacity: isDisabled ? 0.7 : 1,
                  child: Container(
                    height: 48,
                    constraints: const BoxConstraints(minWidth: 140, maxWidth: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFFFF3366),
                          Color(0xFFDD0426),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(12),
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
                              style: TextStyle(
                                fontFamily: 'Barlow',
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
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
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 14,
                        color: Colors.white,
                        decoration: TextDecoration.underline,
                      ),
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
      children: const [
        Expanded(child: Divider(color: Color(0xFF454C53))),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'Or with',
            style: TextStyle(color: Color(0xFFA5A5A5)),
          ),
        ),
        Expanded(child: Divider(color: Color(0xFF454C53))),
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
                onTap:
                    (_isGoogleLoading || isSigninLoading) ? null : _handleGoogleAuth,
                isLoading: _isGoogleLoading,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _SocialButton(
                asset: const AssetGenImage('assets/images/apple.png'),
                label: 'Apple',
                onTap: isSigninLoading || _isGoogleLoading ? null : () {},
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
        Navigator.of(context).pushReplacement(
          softFadeSlideRoute(const SignupScreen()),
        );
      },
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            "Don't have an account?",
            style: TextStyle(color: Color(0xFFA5A5A5)),
          ),
          SizedBox(width: 8),
          Text(
            'Sign up',
            style: TextStyle(
              color: Color(0xFFDD0426),
              decoration: TextDecoration.underline,
            ),
          ),
        ],
      ),
    );
  }

  void _handleState(BuildContext context, SigninState state) {
    if (state.status == SigninStatus.failure && state.message != null) {
      showErrorPopup(
        context,
        title: 'Sign in failed',
        message: state.message!,
      );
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
          border: Border.all(color: const Color(0xFF454C53)),
          borderRadius: BorderRadius.circular(6),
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
                width: 24,
                height: 24,
                fit: BoxFit.contain,
              ),
              const SizedBox(width: 10),
              Text(
                label,
                style: const TextStyle(color: Colors.white),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
