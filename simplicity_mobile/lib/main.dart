import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:simplicity_mobile/screens/dashboard_screen.dart';
import 'firebase_options.dart';
import 'screens/onboarding_screen.dart';
import 'services/api_service.dart';
import 'models/user_settings.dart';
import 'services/push_notification_service.dart';
import 'services/user_settings_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Ensure any debug baseline paints stay off to avoid yellow underlines in text.
  debugPaintBaselinesEnabled = false;

  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
  await PushNotificationService.instance.initialize();

  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  final Future<bool> Function()? initializeSession;
  final WidgetBuilder? authenticatedHomeBuilder;
  final WidgetBuilder? unauthenticatedHomeBuilder;

  const MyApp({
    super.key,
    this.initializeSession,
    this.authenticatedHomeBuilder,
    this.unauthenticatedHomeBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(390, 844),
      minTextAdapt: true,
      builder: (context, child) {
        return ValueListenableBuilder<UserSettings?>(
          valueListenable: UserSettingsService.instance.settings,
          builder: (context, settings, _) {
            return MaterialApp(
              title: 'Simplicity',
              theme: AppTheme.build(brightness: Brightness.light),
              darkTheme: AppTheme.build(brightness: Brightness.dark),
              themeMode: _themeModeFor(settings?.theme),
              debugShowCheckedModeBanner: false,
              home:
                  child ??
                  _AppBootstrapScreen(
                    initializeSession: initializeSession,
                    authenticatedHomeBuilder: authenticatedHomeBuilder,
                    unauthenticatedHomeBuilder: unauthenticatedHomeBuilder,
                  ),
            );
          },
        );
      },
      child: _AppBootstrapScreen(
        initializeSession: initializeSession,
        authenticatedHomeBuilder: authenticatedHomeBuilder,
        unauthenticatedHomeBuilder: unauthenticatedHomeBuilder,
      ),
    );
  }
}

ThemeMode _themeModeFor(String? value) {
  switch (value) {
    case 'light':
      return ThemeMode.light;
    case 'dark':
      return ThemeMode.dark;
    default:
      return ThemeMode.system;
  }
}

class _AppBootstrapScreen extends StatefulWidget {
  final Future<bool> Function()? initializeSession;
  final WidgetBuilder? authenticatedHomeBuilder;
  final WidgetBuilder? unauthenticatedHomeBuilder;

  const _AppBootstrapScreen({
    this.initializeSession,
    this.authenticatedHomeBuilder,
    this.unauthenticatedHomeBuilder,
  });

  @override
  State<_AppBootstrapScreen> createState() => _AppBootstrapScreenState();
}

class _AppBootstrapScreenState extends State<_AppBootstrapScreen> {
  late final Future<bool> _sessionFuture;

  @override
  void initState() {
    super.initState();
    _sessionFuture =
        (widget.initializeSession ?? ApiService.initializeAuthSession)();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _sessionFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _AuthBootstrapLoading();
        }

        if (snapshot.data == true) {
          UserSettingsService.instance.load();
          return widget.authenticatedHomeBuilder?.call(context) ??
              const DashboardScreen(initialIndex: 0);
        }

        return widget.unauthenticatedHomeBuilder?.call(context) ??
            const OnboardingScreen();
      },
    );
  }
}

class _AuthBootstrapLoading extends StatelessWidget {
  const _AuthBootstrapLoading();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121213),
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 82,
                height: 82,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.05),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: const _SimplicityMark(),
              ),
              const SizedBox(height: 20),
              const Text(
                'SIMPLICITY',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontWeight: FontWeight.w900,
                  fontSize: 28,
                  color: Colors.white,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Đang khôi phục phiên đăng nhập...',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 14,
                  color: Color(0xFFA5A5A5),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: 148,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: const LinearProgressIndicator(
                    minHeight: 5,
                    backgroundColor: Color(0xFF27292D),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Color(0xFFF8133C),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SimplicityMark extends StatelessWidget {
  const _SimplicityMark();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _SimplicityMarkPainter());
  }
}

class _SimplicityMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.12;
    final rect = Offset.zero & size;

    final basePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    final accentPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFF8133C), Color(0xFFDD0426)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    final upperArc = Path()
      ..moveTo(size.width * 0.78, size.height * 0.2)
      ..quadraticBezierTo(
        size.width * 0.26,
        size.height * 0.02,
        size.width * 0.24,
        size.height * 0.42,
      )
      ..quadraticBezierTo(
        size.width * 0.23,
        size.height * 0.58,
        size.width * 0.46,
        size.height * 0.62,
      );

    final lowerArc = Path()
      ..moveTo(size.width * 0.24, size.height * 0.8)
      ..quadraticBezierTo(
        size.width * 0.76,
        size.height * 0.98,
        size.width * 0.78,
        size.height * 0.58,
      )
      ..quadraticBezierTo(
        size.width * 0.79,
        size.height * 0.43,
        size.width * 0.54,
        size.height * 0.38,
      );

    canvas.drawPath(upperArc, basePaint);
    canvas.drawPath(lowerArc, accentPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
