import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'screens/onboarding_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Ensure any debug baseline paints stay off to avoid yellow underlines in text.
  debugPaintBaselinesEnabled = false;
  
  SystemChrome.setEnabledSystemUIMode(
    SystemUiMode.immersiveSticky,
  );
  
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final baseTextTheme = ThemeData().textTheme.apply(fontFamily: 'Barlow');
    const titleWeight = FontWeight.w700;

    return ScreenUtilInit(
      designSize: const Size(390, 844),
      minTextAdapt: true,
      builder: (context, child) {
        return MaterialApp(
          title: 'Simplicity',
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFDD0426)),
            useMaterial3: true,
            fontFamily: 'Barlow',
            textTheme: baseTextTheme.copyWith(
              headlineLarge:
                  baseTextTheme.headlineLarge?.copyWith(fontWeight: titleWeight),
              headlineMedium:
                  baseTextTheme.headlineMedium?.copyWith(fontWeight: titleWeight),
              headlineSmall:
                  baseTextTheme.headlineSmall?.copyWith(fontWeight: titleWeight),
              titleLarge:
                  baseTextTheme.titleLarge?.copyWith(fontWeight: titleWeight),
              titleMedium:
                  baseTextTheme.titleMedium?.copyWith(fontWeight: titleWeight),
              titleSmall:
                  baseTextTheme.titleSmall?.copyWith(fontWeight: titleWeight),
            ),
            pageTransitionsTheme: const PageTransitionsTheme(
              builders: {
                TargetPlatform.android: ZoomPageTransitionsBuilder(),
                TargetPlatform.iOS: ZoomPageTransitionsBuilder(),
                TargetPlatform.macOS: ZoomPageTransitionsBuilder(),
                TargetPlatform.windows: ZoomPageTransitionsBuilder(),
                TargetPlatform.linux: ZoomPageTransitionsBuilder(),
              },
            ),
          ),
          debugShowCheckedModeBanner: false,
          home: child ?? const OnboardingScreen(),
        );
      },
      child: const OnboardingScreen(),
    );
  }
}
