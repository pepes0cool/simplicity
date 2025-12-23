import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A utility class for managing the system UI visibility, specifically the status bar.
class StatusBarHelper {
  /// Hides the status bar.
  static void hide() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: [SystemUiOverlay.bottom]);
  }

  /// Shows the status bar.
  static void show() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
  }

  /// Sets the status bar to be transparent.
  static void setTransparent() {
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light, // For light icons on dark background
      statusBarBrightness: Brightness.dark, // For iOS
    ));
  }

  /// Shows the status bar for a specified duration, then hides it again.
  /// Also makes the status bar transparent.
  ///
  /// [duration] defaults to 3 seconds.
  static void showTransparentForDuration({Duration duration = const Duration(seconds: 3)}) {
    setTransparent();
    show();
    Future.delayed(duration, () {
      hide();
    });
  }
}
