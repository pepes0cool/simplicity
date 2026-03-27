import 'package:flutter/material.dart';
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

const _backgroundColor = Color(0xFF121213);
const _primaryColor = Color(0xFFF8133C);
const _borderColor = Color(0xFF393939);
const _mutedColor = Color(0xFFDEDEDE);
const _contentMaxWidth = 358.0;

const _headerTitleStyle = TextStyle(
  fontFamily: 'Barlow',
  fontWeight: FontWeight.w700,
  fontSize: 16,
  height: 1.0,
  color: Colors.white,
);

const _heroTitleStyle = TextStyle(
  fontFamily: 'Barlow',
  fontWeight: FontWeight.w900,
  fontSize: 32,
  height: 1.5,
  color: Colors.white,
);

const _descriptionStyle = TextStyle(
  fontFamily: 'FS PF BeauSans Pro',
  fontWeight: FontWeight.w400,
  fontSize: 16,
  height: 1.5,
  color: Colors.white,
);

const _smallTextStyle = TextStyle(
  fontFamily: 'FS PF BeauSans Pro',
  fontWeight: FontWeight.w400,
  fontSize: 14,
  height: 1.5,
  color: _mutedColor,
);

const _buttonTextStyle = TextStyle(
  fontFamily: 'FS PF BeauSans Pro',
  fontWeight: FontWeight.w400,
  fontSize: 14,
  height: 1.3,
  color: Colors.white,
);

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

    switch (result) {
      case GoogleAuthExistingUserResult():
        ApiService.setAuthSession(
          accessToken: result.token,
          refreshToken: result.refreshToken,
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
        if (!mounted) return;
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
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        color: _backgroundColor,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: _contentMaxWidth,
                        ),
                        child: Column(
                          children: [
                            const SizedBox(height: 12),
                            _buildHeader(context),
                            const SizedBox(height: 142),
                            _buildBody(context),
                            const SizedBox(height: 24),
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
              padding: EdgeInsets.symmetric(horizontal: 32),
              child: Center(
                child: Text('CREATE AN ACCOUNT', style: _headerTitleStyle),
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
        const Column(
          children: [
            Text(
              'START YOUR JOURNEY',
              textAlign: TextAlign.center,
              style: _heroTitleStyle,
            ),
            SizedBox(height: 12),
            Text(
              'Create your account to unlock AI workouts, smart nutrition, and a community that keeps you motivated every day.',
              textAlign: TextAlign.center,
              style: _descriptionStyle,
            ),
          ],
        ),
        const SizedBox(height: 24),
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
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Center(
              child: Text('Get started', style: _buttonTextStyle),
            ),
          ),
        ),
        const SizedBox(height: 24),
        const _DividerLabel(),
        const SizedBox(height: 24),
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
            SizedBox(width: 16),
            Expanded(
              child: _SocialButton(
                asset: AssetGenImage('assets/images/apple.png'),
                iconWidth: 17,
                iconHeight: 20,
                label: 'Apple',
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        GestureDetector(
          onTap: () {
            Navigator.of(
              context,
            ).push(softFadeSlideRoute(const SigninScreen()));
          },
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Already a member?',
                style: TextStyle(
                  fontFamily: 'FS PF BeauSans Pro',
                  fontWeight: FontWeight.w400,
                  fontSize: 14,
                  height: 1.5,
                  color: Colors.white,
                ),
              ),
              SizedBox(width: 12),
              Text(
                'Sign in',
                style: TextStyle(
                  fontFamily: 'FS PF BeauSans Pro',
                  fontWeight: FontWeight.w400,
                  fontSize: 14,
                  height: 1.5,
                  color: _primaryColor,
                ),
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
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: const Text('Or with', style: _smallTextStyle),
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
          borderRadius: BorderRadius.circular(10),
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
              const SizedBox(width: 12),
              Text(label, style: _smallTextStyle),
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
