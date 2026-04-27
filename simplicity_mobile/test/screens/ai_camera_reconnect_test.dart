import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simplicity_mobile/screens/ai_camera_screen.dart';
import 'package:simplicity_mobile/services/frame_source.dart';
import 'package:simplicity_mobile/services/pose_ws_client.dart';

Uint8List _makeSyntheticJpeg() {
  final image = img.Image(width: 32, height: 24);
  img.fill(image, color: img.ColorRgb8(50, 50, 50));
  return Uint8List.fromList(img.encodeJpg(image, quality: 50));
}

/// Drain all async microtask chains — essential when functions like
/// _reconnectNow contain multiple `await` hops (including `await null`).
Future<void> _drainMicrotasks(WidgetTester tester, {int rounds = 8}) async {
  for (int i = 0; i < rounds; i++) {
    await tester.pump();
  }
}

Future<void> _pumpBootstrap(WidgetTester tester) async {
  await _drainMicrotasks(tester);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
      'disconnect shows Reconnecting banner then clears after backoff',
      (tester) async {
    final wsClient = FakePoseWsClient();
    final frameSource =
        ReplayFrameSource(frames: [_makeSyntheticJpeg()]);

    await tester.pumpWidget(
      MaterialApp(
        home: AiCameraScreen(
          wsUrl: 'ws://test',
          workoutToken: 'tok',
          exerciseKey: 'squat',
          exerciseName: 'Squat',
          frameSource: frameSource,
          poseWsClient: wsClient,
        ),
      ),
    );

    await _pumpBootstrap(tester);

    // Initially no reconnect banner.
    expect(find.textContaining('Reconnecting'), findsNothing);

    // Simulate server disconnect.
    wsClient.simulateDisconnect();
    await _drainMicrotasks(tester);

    // Reconnecting banner should appear.
    expect(find.textContaining('Reconnecting'), findsOneWidget);

    // Advance past the 1s backoff timer for attempt 1, then drain microtasks.
    await tester.pump(const Duration(seconds: 2));
    await _drainMicrotasks(tester);

    // After successful reconnect, banner should disappear.
    expect(find.textContaining('Reconnecting'), findsNothing);
  });

  testWidgets('three consecutive disconnects show error screen',
      (tester) async {
    final wsClient = FakePoseWsClient();
    final frameSource =
        ReplayFrameSource(frames: [_makeSyntheticJpeg()]);

    await tester.pumpWidget(
      MaterialApp(
        home: AiCameraScreen(
          wsUrl: 'ws://test',
          workoutToken: 'tok',
          exerciseKey: 'pushup',
          exerciseName: 'Push-up',
          frameSource: frameSource,
          poseWsClient: wsClient,
        ),
      ),
    );
    await _pumpBootstrap(tester);

    // Helper: simulate a disconnect + advance past its backoff.
    Future<void> disconnect({required int backoffSecs}) async {
      wsClient.simulateDisconnect();
      await _drainMicrotasks(tester); // deliver onDone + setState
      await tester.pump(Duration(seconds: backoffSecs + 1)); // fire backoff timer
      await _drainMicrotasks(tester); // let _reconnectNow() complete
    }

    await disconnect(backoffSecs: 1); // attempt 1 → reconnect succeeds
    await disconnect(backoffSecs: 2); // attempt 2 → reconnect succeeds

    // Attempt 3 exhausts maxReconnectAttempts → error screen immediately.
    wsClient.simulateDisconnect();
    await _drainMicrotasks(tester);
    // No backoff needed — _fail() is called synchronously from _handleWsDrop.

    expect(find.textContaining('Could not reconnect'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('4401 close code shows auth error without reconnect banner',
      (tester) async {
    final wsClient = FakePoseWsClient();
    final frameSource =
        ReplayFrameSource(frames: [_makeSyntheticJpeg()]);

    await tester.pumpWidget(
      MaterialApp(
        home: AiCameraScreen(
          wsUrl: 'ws://test',
          workoutToken: 'bad-token',
          exerciseKey: 'pushup',
          exerciseName: 'Push-up',
          frameSource: frameSource,
          poseWsClient: wsClient,
        ),
      ),
    );
    await _pumpBootstrap(tester);

    wsClient.simulateDisconnect(closeCode: 4401);
    await _drainMicrotasks(tester);

    expect(find.textContaining('rejected the auth token'), findsOneWidget);
    expect(find.textContaining('Reconnecting'), findsNothing);
  });
}
