import 'package:flutter/material.dart';

Route<T> softFadeSlideRoute<T>(
  Widget page, {
  Offset begin = const Offset(0.08, 0),
  Duration duration = const Duration(milliseconds: 320),
}) {
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionDuration: duration,
    reverseTransitionDuration: const Duration(milliseconds: 280),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final offsetAnimation =
          Tween<Offset>(begin: begin, end: Offset.zero).animate(curved);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(position: offsetAnimation, child: child),
      );
    },
  );
}
