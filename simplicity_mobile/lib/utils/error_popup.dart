import 'package:flutter/material.dart';

Future<void> showErrorPopup(
  BuildContext context, {
  String title = 'Something went wrong',
  required String message,
}) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Error',
    barrierColor: Colors.black.withOpacity(0.55),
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
            child: Center(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 24),
                    padding: const EdgeInsets.fromLTRB(18, 30, 18, 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDD0426),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.45),
                          blurRadius: 28,
                          offset: const Offset(0, 18),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: 10),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          message,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            height: 1.5,
                            color: Colors.white70,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.all(6),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextButton(
                                  onPressed: () => Navigator.of(context).maybePop(),
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    backgroundColor: Colors.white.withOpacity(0.12),
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 12),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      side: BorderSide(
                                        color: Colors.white.withOpacity(0.22),
                                      ),
                                    ),
                                  ),
                                  child: const Text(
                                    'Close',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextButton(
                                  onPressed: () => Navigator.of(context).maybePop(),
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFFDD0426),
                                    backgroundColor: Colors.white,
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 12),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: const Text(
                                    'Got it',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: -28,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        height: 56,
                        width: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Container(
                            height: 44,
                            width: 44,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFFDD0426),
                            ),
                            child: const Icon(
                              Icons.close,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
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
    return 'This email is already registered. Try signing in or use another email.';
  }

  if (lower.contains('401') || lower.contains('unauthor')) {
    return 'You are not signed up yet. Create an account to continue.';
  }

  if (lower.contains('invalid') ||
      lower.contains('wrong password') ||
      lower.contains('incorrect') ||
      lower.contains('credential')) {
    return 'Email or password is incorrect. Please try again.';
  }

  if (lower.contains('timeout') || lower.contains('connection')) {
    return 'Network is a bit slow. Please check your connection and retry.';
  }

  if (lower.contains('500') || lower.contains('server')) {
    return 'Our server is busy right now. Please try again in a moment.';
  }

  return 'Something went wrong. Please try again.';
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
