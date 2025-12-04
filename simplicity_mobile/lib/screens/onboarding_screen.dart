import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simplicity_mobile/screens/onboarding2_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  Timer? _statusBarTimer;
  Timer? _navigationTimer;
  late final AnimationController _controller;
  late final Animation<double> _animation;
  final List<String> _onboardingAssets = const [
    'assets/images/1_onboarding_2.png',
    'assets/images/2_onboarding_2.png',
    'assets/images/3_onboarding_2.png',
  ];
  bool _imagesPrecached = false;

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

    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ));

    // Increased delay before starting the animation
    _navigationTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      _controller.forward().whenComplete(() {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          PageRouteBuilder(
            pageBuilder: (_, __, ___) => const Onboarding2Screen(),
            transitionDuration: const Duration(milliseconds: 800),
            transitionsBuilder: (_, animation, __, child) {
              return FadeTransition(
                opacity: animation,
                child: child,
              );
            },
          ),
        );
      });
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_imagesPrecached) return;
    for (final path in _onboardingAssets) {
      precacheImage(AssetImage(path), context);
    }
    _imagesPrecached = true;
  }

  void _handleTap(TapDownDetails details) {
    final Size size = MediaQuery.of(context).size;
    final double cornerSize = 50.0;

    final bool isTopLeft = details.globalPosition.dx < cornerSize &&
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
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual,
          overlays: SystemUiOverlay.values);
      SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ));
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
      backgroundColor: const Color(0xFFDD0426),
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
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(
                  'assets/images/logo.png',
                  width: 36,
                  height: 36,
                  errorBuilder: (context, error, stackTrace) {
                    return const Icon(
                      Icons.fitness_center,
                      size: 36,
                      color: Colors.white,
                    );
                  },
                ),
                const SizedBox(width: 10),
                const Text(
                  'SIMPLICITY',
                  style: TextStyle(
                    fontFamily: 'BebasNeue',
                    fontSize: 40,
                    fontWeight: FontWeight.w400,
                    color: Colors.white,
                    letterSpacing: 1.0,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
