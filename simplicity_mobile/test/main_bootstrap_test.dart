import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simplicity_mobile/main.dart';

void main() {
  testWidgets('shows loading state while auth bootstrap is pending', (
    tester,
  ) async {
    final completer = Completer<bool>();

    await tester.pumpWidget(MyApp(initializeSession: () => completer.future));

    expect(find.text('Restoring your session...'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });

  testWidgets(
    'shows unauthenticated home when session bootstrap returns false',
    (tester) async {
      await tester.pumpWidget(
        const MyApp(
          initializeSession: _falseInitializer,
          unauthenticatedHomeBuilder: _unauthenticatedHome,
        ),
      );
      await tester.pump();

      expect(find.text('Please sign in'), findsOneWidget);
      expect(find.text('Authenticated area'), findsNothing);
    },
  );

  testWidgets('shows authenticated home when session bootstrap returns true', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MyApp(
        initializeSession: _trueInitializer,
        authenticatedHomeBuilder: _authenticatedHome,
      ),
    );
    await tester.pump();

    expect(find.text('Authenticated area'), findsOneWidget);
    expect(find.text('Please sign in'), findsNothing);
  });
}

Future<bool> _falseInitializer() async => false;

Future<bool> _trueInitializer() async => true;

Widget _authenticatedHome(BuildContext context) {
  return const Scaffold(body: Center(child: Text('Authenticated area')));
}

Widget _unauthenticatedHome(BuildContext context) {
  return const Scaffold(body: Center(child: Text('Please sign in')));
}
