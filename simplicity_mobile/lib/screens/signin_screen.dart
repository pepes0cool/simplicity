import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/bloc/signin/signin_cubit.dart';
import 'package:simplicity_mobile/screens/dashboard_screen.dart';
import 'package:simplicity_mobile/utils/error_popup.dart';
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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        IntrinsicWidth(
          child: GestureDetector(
            onTap: () {
              blocContext.read<SigninCubit>().signIn(
                    _emailController.text.trim(),
                    _passwordController.text.trim(),
                  );
            },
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
              child: const Center(
                child: Text(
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
        const SizedBox(width: 16),
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: GestureDetector(
              onTap: () {},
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
      ],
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
    return Row(
      children: [
        Expanded(
          child: _SocialButton(
            asset: const AssetGenImage('assets/images/google.png'),
            label: 'Google',
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _SocialButton(
            asset: const AssetGenImage('assets/images/apple.png'),
            label: 'Apple',
          ),
        ),
      ],
    );
  }

  Widget _buildSignUpPrompt() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: const [
        Text(
          "Don't have account?",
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
        MaterialPageRoute(
          builder: (_) => const DashboardScreen(initialIndex: 0),
        ),
        (_) => false,
      );
    }
  }
}

class _SocialButton extends StatelessWidget {
  final AssetGenImage asset;
  final String label;

  const _SocialButton({
    required this.asset,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFF454C53)),
        borderRadius: BorderRadius.circular(6),
      ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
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
      ),
    );
  }
}
