import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simplicity_mobile/screens/signin_screen.dart';

void main() {
  Widget buildSubject() {
    return ScreenUtilInit(
      designSize: const Size(390, 844),
      minTextAdapt: true,
      builder: (context, child) => const MaterialApp(home: SigninScreen()),
    );
  }

  testWidgets('forgot-password flow can change email and clears reset state', (
    tester,
  ) async {
    await tester.pumpWidget(buildSubject());

    await tester.enterText(find.byType(TextField).first, 'user@example.com');
    await tester.ensureVisible(find.text('Forgot password?'));
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();

    final sheetState =
        tester.state(find.byType(ForgotPasswordSheet)) as dynamic;
    sheetState.debugAdvanceToResetStep(
      'If an account exists, a reset code was sent.',
    );
    await tester.pumpAndSettle();

    expect(find.text('Reset password'), findsOneWidget);
    expect(
      find.text('If an account exists, a reset code was sent.'),
      findsOneWidget,
    );

    await tester.enterText(
      find.widgetWithText(TextField, '6-digit code'),
      '123456',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'New password'),
      'password123',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Confirm password'),
      'password123',
    );

    await tester.tap(find.text('Change email'));
    await tester.pumpAndSettle();

    expect(find.text('Send reset code'), findsOneWidget);
    expect(find.text('Reset password'), findsNothing);
    expect(
      find.text('If an account exists, a reset code was sent.'),
      findsNothing,
    );
    expect(find.text('123456'), findsNothing);
    expect(find.text('password123'), findsNothing);

    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('successful reset clears parent password and preserves email', (
    tester,
  ) async {
    await tester.pumpWidget(buildSubject());

    await tester.enterText(find.byType(TextField).first, 'user@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'old-password');

    final screenState = tester.state(find.byType(SigninScreen)) as dynamic;
    screenState.debugHandleForgotPasswordResult(
      const ForgotPasswordResult(email: 'user@example.com'),
    );
    await tester.pump();

    expect(
      find.text('Password reset successfully. Please sign in again.'),
      findsOneWidget,
    );
    expect(find.text('user@example.com'), findsOneWidget);
    expect(find.text('old-password'), findsNothing);

    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('forgot-password sheet cannot be dismissed by barrier tap', (
    tester,
  ) async {
    await tester.pumpWidget(buildSubject());

    await tester.ensureVisible(find.text('Forgot password?'));
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();

    expect(find.byType(ForgotPasswordSheet), findsOneWidget);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(find.byType(ForgotPasswordSheet), findsOneWidget);

    final closeButton = find.widgetWithIcon(IconButton, Icons.close_rounded);
    expect(tester.widget<IconButton>(closeButton).onPressed, isNotNull);

    await tester.tap(closeButton);
    await tester.pumpAndSettle();

    expect(find.byType(ForgotPasswordSheet), findsNothing);

    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('forgot-password actions are disabled while loading', (
    tester,
  ) async {
    await tester.pumpWidget(buildSubject());

    await tester.ensureVisible(find.text('Forgot password?'));
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();

    final sheetState =
        tester.state(find.byType(ForgotPasswordSheet)) as dynamic;
    sheetState.debugAdvanceToResetStep(
      'If an account exists, a reset code was sent.',
    );
    sheetState.debugSetLoading(true);
    await tester.pump();

    final closeButton = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.close_rounded),
    );
    final resendButton = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Resend code'),
    );
    final changeEmailButton = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Change email'),
    );
    final resetButton = tester.widget<FilledButton>(find.byType(FilledButton));

    expect(closeButton.onPressed, isNull);
    expect(resendButton.onPressed, isNull);
    expect(changeEmailButton.onPressed, isNull);
    expect(resetButton.onPressed, isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
  });
}
