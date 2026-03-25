import 'dart:math' as math;

import 'package:flutter/material.dart';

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
                                          color: Colors.white.withValues(alpha: 0.06),
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color:
                                                Colors.black.withValues(alpha: 0.32),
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
                                            borderRadius:
                                                BorderRadius.circular(12),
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
                                            borderRadius:
                                                BorderRadius.circular(12),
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
  final raw = error.toString();
  final lower = raw.toLowerCase();

  final extracted = _extractServerMessage(raw);
  if (extracted != null && extracted.isNotEmpty) {
    return extracted;
  }

  if (lower.contains('email') &&
      (lower.contains('exist') ||
          lower.contains('used') ||
          lower.contains('taken'))) {
    return 'This email is already registered. Sign in instead or use another address.';
  }

  if ((lower.contains('otp') || lower.contains('verification code')) &&
      lower.contains('expired')) {
    return 'Your verification code expired. Request a new one and try again.';
  }

  if ((lower.contains('otp') || lower.contains('verification code')) &&
      (lower.contains('invalid') || lower.contains('wrong'))) {
    return 'The verification code is invalid. Please try again.';
  }

  if (lower.contains('401') || lower.contains('unauthor') || lower.contains('expired')) {
    return 'Your session has expired. Please sign in again to continue.';
  }

  if (lower.contains('403') || lower.contains('permission') || lower.contains('forbidden')) {
    return 'You do not have permission to perform this action.';
  }

  if (lower.contains('invalid') ||
      lower.contains('wrong password') ||
      lower.contains('incorrect') ||
      lower.contains('credential')) {
    return 'Email or password is incorrect. Please try again.';
  }

  if (lower.contains('timeout') ||
      lower.contains('connection') ||
      lower.contains('socket') ||
      lower.contains('network')) {
    return 'Connection seems unstable. Check your internet and try again.';
  }

  if (lower.contains('500') || lower.contains('server')) {
    return 'We are having trouble on our side. Please try again in a moment.';
  }

  return 'Something unexpected happened. Please try again shortly.';
}

String? _extractServerMessage(String raw) {
  final messageKeyMatch =
      RegExp(r'message[^:]*[:=]\s*\"?([^\"\n]+)').firstMatch(raw);
  if (messageKeyMatch != null) {
    final candidate = messageKeyMatch.group(1)?.trim();
    if (candidate != null && candidate.isNotEmpty) {
      return candidate;
    }
  }

  if (raw.contains(':')) {
    final candidate = raw.split(':').last.trim();
    if (candidate.isNotEmpty &&
        candidate.length < 180 &&
        !RegExp(r'^\d{3}').hasMatch(candidate)) {
      return candidate;
    }
  }
  return null;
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
