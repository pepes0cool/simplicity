import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simplicity_mobile/screens/onboarding2_screen.dart';
import 'package:simplicity_mobile/screens/onboarding_screen.dart';

void main() {
  testWidgets('renders SIMPLICITY wordmark on launch', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      const MaterialApp(home: OnboardingScreen()),
    );

    expect(find.text('SIMPLICITY'), findsOneWidget);

    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('navigates to onboarding step 2 after splash delay', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      const MaterialApp(home: OnboardingScreen()),
    );

    expect(find.byType(Onboarding2Screen), findsNothing);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    expect(find.byType(Onboarding2Screen), findsOneWidget);
    expect(find.text('WORKOUT THAT GET BETTER AS YOU DO'), findsOneWidget);

    await tester.binding.setSurfaceSize(null);
  });
}
