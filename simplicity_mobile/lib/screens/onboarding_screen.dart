import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/screens/onboarding2_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  static const _backgroundColor = AppColors.primaryAccent;
  static const _logoSize = 40.0;
  static const _logoGap = 10.0;
  static const _wordmarkStyle = TextStyle(
    fontFamily: 'Barlow',
    fontSize: 40,
    fontWeight: FontWeight.w900,
    height: 1.2,
    color: Colors.white,
  );

  Timer? _statusBarTimer;
  Timer? _navigationTimer;
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut, // A smoother curve
    );

    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
    );

    // Increased delay before starting the animation
    _navigationTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      _controller.forward().whenComplete(() {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) =>
                const Onboarding2Screen(),
            transitionDuration: const Duration(milliseconds: 800),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return FadeTransition(opacity: animation, child: child);
                },
          ),
        );
      });
    });
  }

  void _handleTap(TapDownDetails details) {
    final Size size = MediaQuery.of(context).size;
    final double cornerSize = 50.0;

    final bool isTopLeft =
        details.globalPosition.dx < cornerSize &&
        details.globalPosition.dy < cornerSize;
    final bool isTopRight =
        details.globalPosition.dx > size.width - cornerSize &&
        details.globalPosition.dy < cornerSize;
    final bool isBottomLeft =
        details.globalPosition.dx < cornerSize &&
        details.globalPosition.dy > size.height - cornerSize;
    final bool isBottomRight =
        details.globalPosition.dx > size.width - cornerSize &&
        details.globalPosition.dy > size.height - cornerSize;

    if (isTopLeft || isTopRight || isBottomLeft || isBottomRight) {
      _statusBarTimer?.cancel();
      SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: SystemUiOverlay.values,
      );
      SystemChrome.setSystemUIOverlayStyle(
        const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
        ),
      );
      _statusBarTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) {
          SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
        }
      });
    }
  }

  @override
  void dispose() {
    _statusBarTimer?.cancel();
    _navigationTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      body: GestureDetector(
        onTapDown: _handleTap,
        child: AnimatedBuilder(
          animation: _animation,
          builder: (context, child) {
            return Opacity(
              opacity: 1.0 - _animation.value,
              child: Transform.scale(
                scale: 1.0 - _animation.value,
                child: child,
              ),
            );
          },
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Assets.images.logo.svg(
                    width: _logoSize,
                    height: _logoSize,
                    colorFilter: const ColorFilter.mode(
                      Colors.white,
                      BlendMode.srcIn,
                    ),
                  ),
                  const SizedBox(width: _logoGap),
                  const Text('SIMPLICITY', style: _wordmarkStyle),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
