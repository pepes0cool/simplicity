import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/services/api_service.dart';

Future<void> showErrorPopup(
  BuildContext context, {
  String title = 'Task failed',
  required String message,
  VoidCallback? onRetry,
}) {
  const primaryColor = Color(0xFFDD0426);
  const accentColor = Color(0xFFF6A833);
  const panelColor = Color(0xFF0F0F10);
  const buttonSurface = Color(0xFF1C1C1E);

  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Error',
    barrierColor: Colors.black.withValues(alpha: 0.55),
    transitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (context, animation, secondaryAnimation) {
      return const SizedBox.shrink();
    },
    transitionBuilder: (context, animation, secondaryAnimation, _) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.04),
            end: Offset.zero,
          ).animate(curved),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.97, end: 1.0).animate(curved),
            child: Builder(
              builder: (context) {
                final dialogWidth = math.min(
                  400.0,
                  math.max(300.0, MediaQuery.of(context).size.width * 0.9),
                );

                return Center(
                  child: SizedBox(
                    width: dialogWidth,
                    child: Container(
                      decoration: BoxDecoration(
                        color: panelColor,
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.38),
                            blurRadius: 26,
                            offset: const Offset(0, 18),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            height: 140,
                            child: Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(22),
                                  ),
                                  child: ClipPath(
                                    clipper: _HeaderWaveClipper(),
                                    child: Container(
                                      height: 140,
                                      decoration: const BoxDecoration(
                                        color: primaryColor,
                                      ),
                                    ),
                                  ),
                                ),
                                Align(
                                  alignment: Alignment.topCenter,
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 14),
                                    child: Container(
                                      height: 72,
                                      width: 72,
                                      decoration: BoxDecoration(
                                        color: buttonSurface,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white.withValues(
                                            alpha: 0.06,
                                          ),
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: 0.32,
                                            ),
                                            blurRadius: 18,
                                            offset: const Offset(0, 8),
                                          ),
                                        ],
                                      ),
                                      child: Center(
                                        child: Container(
                                          height: 52,
                                          width: 52,
                                          decoration: const BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: primaryColor,
                                          ),
                                          child: const Icon(
                                            Icons.error_outline,
                                            color: Colors.white,
                                            size: 28,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  title,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontFamily: 'Barlow',
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: primaryColor,
                                    letterSpacing: 0.2,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  message,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'Barlow',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    height: 1.6,
                                    color: Colors.white.withValues(alpha: 0.82),
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextButton(
                                        onPressed: () =>
                                            Navigator.of(context).maybePop(),
                                        style: TextButton.styleFrom(
                                          backgroundColor: primaryColor,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 13,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                        ),
                                        child: const Text(
                                          'Close',
                                          style: TextStyle(
                                            fontFamily: 'Barlow',
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: TextButton(
                                        onPressed: () {
                                          Navigator.of(context).maybePop();
                                          onRetry?.call();
                                        },
                                        style: TextButton.styleFrom(
                                          backgroundColor: buttonSurface,
                                          foregroundColor: accentColor,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 13,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            side: const BorderSide(
                                              color: accentColor,
                                              width: 1.2,
                                            ),
                                          ),
                                        ),
                                        child: const Text(
                                          'Retry',
                                          style: TextStyle(
                                            fontFamily: 'Barlow',
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
    },
  );
}

String friendlyErrorMessage(Object error) {
  if (error is ApiException) {
    final code = error.errorCode;
    if (code != null) {
      switch (code) {
        case 'AUTH_EMAIL_NOT_FOUND':
          return 'Email does not exist.';
        case 'AUTH_PASSWORD_INCORRECT':
          return 'Incorrect password.';
        case 'AUTH_INVALID_CREDENTIALS':
          return 'Email or password is incorrect.';
        case 'SIGNUP_EMAIL_ALREADY_REGISTERED':
          return 'This email is already registered.';
        case 'OTP_INVALID':
          return 'Verification code is invalid.';
        case 'OTP_EXPIRED':
          return 'Verification code has expired.';
      }
    }

    if (error.message.trim().isNotEmpty) {
      return error.message.trim();
    }

    if (error.statusCode == 401) {
      return 'Your session has expired. Please sign in again.';
    }
    if (error.statusCode == 403) {
      return 'You do not have permission to perform this action.';
    }
    if (error.statusCode >= 500) {
      return 'Something went wrong on our side. Please try again later.';
    }
  }

  return 'Something unexpected happened. Please try again shortly.';
}

class _HeaderWaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.lineTo(0, size.height * 0.58);
    path.quadraticBezierTo(
      size.width * 0.25,
      size.height * 0.96,
      size.width * 0.5,
      size.height * 0.78,
    );
    path.quadraticBezierTo(
      size.width * 0.75,
      size.height * 0.58,
      size.width,
      size.height * 0.88,
    );
    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
