import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simplicity_mobile/bloc/signup/signup_cubit.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/utils/status_bar_helper.dart';
import 'package:simplicity_mobile/screens/signin_screen.dart';
import 'package:simplicity_mobile/screens/signup_1_screen.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  static const TextStyle _bigTitleStyle = TextStyle(
    fontFamily: 'Barlow',
    fontWeight: FontWeight.w900,
    fontSize: 32,
    height: 1.4,
    color: Colors.white,
  );

  static const TextStyle _smallTextStyle = TextStyle(
    fontFamily: 'FS PF BeauSans Pro',
    fontWeight: FontWeight.w400,
    fontSize: 16,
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
    StatusBarHelper.show();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        color: const Color(0xFF121213),
        child: SafeArea(
          child: Column(
            children: [
              // HEADER (luôn ở trên)
              _buildHeader(context),

              // BODY (center theo chiều cao còn lại)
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
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildJourneyText(),
                                const SizedBox(height: 28),
                                _buildGetStartedButton(),
                                const SizedBox(height: 24),
                                _buildDivider(),
                                const SizedBox(height: 12),
                                _buildSocialButtons(),
                                const SizedBox(height: 28),
                                _buildSignInPrompt(),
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
    );
  }

  // ================= HEADER =================

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: SizedBox(
              width: 36,
              height: 36,
              child: CustomPaint(
                painter: _XIconPainter(),
              ),
            ),
          ),
          const Spacer(),
          const Text(
            'CREATE AN ACCOUNT',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const Spacer(),
          const SizedBox(width: 36),
        ],
      ),
    );
  }

  // ================= BODY =================

  Widget _buildJourneyText() {
    return Column(
      children: [
        const Text(
          'START YOUR JOURNEY',
          textAlign: TextAlign.center,
          style: _bigTitleStyle,
        ),
        const SizedBox(height: 12),
        Text(
          'Create your account to unlock AI workouts, smart nutrition, and a community that keeps you motivated every day.',
          textAlign: TextAlign.center,
          style: _smallTextStyle,
        ),
      ],
    );
  }

  Widget _buildGetStartedButton() {
    return GestureDetector(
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
          gradient: const LinearGradient(
            colors: [
              Color(0xFFFF3366),
              Color(0xFFDD0426),
            ],
          ),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFDD0426).withOpacity(0.35),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: const Center(
          child: Text(
            'Get started',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
      ),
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
            style: _smallTextStyle,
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
            onTap: () {},
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _SocialButton(
            asset: const AssetGenImage('assets/images/apple.png'),
            label: 'Apple',
            onTap: () {},
          ),
        ),
      ],
    );
  }

  Widget _buildSignInPrompt() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'Already a member?',
          style: _smallTextStyle,
        ),
        const SizedBox(width: 12),
        GestureDetector(
          onTap: () {
            Navigator.of(context).push(
              softFadeSlideRoute(const SigninScreen()),
            );
          },
          child: Text(
            'Sign in',
            style: _smallTextStyle.copyWith(
              color: const Color(0xFFDD0426),
              decoration: TextDecoration.underline,
              decorationColor: const Color(0xFFDD0426),
            ),
          ),
        ),
      ],
    );
  }
}

// ================= SOCIAL BUTTON =================

class _SocialButton extends StatelessWidget {
  final AssetGenImage asset;
  final String label;
  final VoidCallback onTap;

  const _SocialButton({
    required this.asset,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFF454C53)),
          borderRadius: BorderRadius.circular(5),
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
            Text(label, style: _SignupScreenState._smallTextStyle),
          ],
        ),
      ),
    );
  }
}

// ================= X ICON =================

class _XIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(size.width * 0.25, size.height * 0.25),
      Offset(size.width * 0.75, size.height * 0.75),
      paint,
    );

    canvas.drawLine(
      Offset(size.width * 0.25, size.height * 0.75),
      Offset(size.width * 0.75, size.height * 0.25),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
