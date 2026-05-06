import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simplicity_mobile/screens/ai_camera_screen.dart';
import 'package:simplicity_mobile/services/frame_source.dart';
import 'package:simplicity_mobile/services/haptic_engine.dart';
import 'package:simplicity_mobile/services/pose_ws_client.dart';
import 'package:simplicity_mobile/services/voice_engine.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

Uint8List _makeSyntheticJpeg({int r = 80, int g = 80, int b = 80}) {
  final image = img.Image(width: 64, height: 48);
  img.fill(image, color: img.ColorRgb8(r, g, b));
  return Uint8List.fromList(img.encodeJpg(image, quality: 72));
}

/// Pump enough frames to let async bootstrap complete.
/// ReplayFrameSource starts a periodic timer, so pumpAndSettle() would loop
/// forever. We pump a tiny duration to drain microtasks + start timers.
Future<void> _pumpBootstrap(WidgetTester tester) async {
  await tester.pump(); // first microtask batch (bootstrap starts)
  await tester.pump(); // second batch (SharedPreferences + FakePoseWsClient)
  await tester.pump(); // ensure setState from bootstrap fires
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('reps increment, voice speaks, haptic fires, Done pops result', (
    WidgetTester tester,
  ) async {
    final voice = FakeVoiceEngine();
    final haptic = FakeHapticEngine();
    final wsClient = FakePoseWsClient();
    final frameSource = ReplayFrameSource(
      frames: [_makeSyntheticJpeg()],
      interval: const Duration(milliseconds: 100),
    );

    AiCameraSessionResult? poppedResult;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => ElevatedButton(
            onPressed: () async {
              poppedResult = await Navigator.push<AiCameraSessionResult>(
                ctx,
                MaterialPageRoute(
                  builder: (_) => AiCameraScreen(
                    wsUrl: 'ws://test-host/ws',
                    workoutToken: 'fake-token',
                    exerciseKey: 'pushup',
                    exerciseName: 'Push-up',
                    frameSource: frameSource,
                    poseWsClient: wsClient,
                    voiceEngine: voice,
                    hapticEngine: haptic,
                  ),
                ),
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await _pumpBootstrap(tester);

    // Advance past 2s calibration delay.
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    // Push server messages that increment reps 0 → 1 → 2 → 3.
    wsClient.pushMessage({'reps': 1, 'form_status': 'good', 'violations': []});
    await tester.pump();

    wsClient.pushMessage({'reps': 2, 'form_status': 'good', 'violations': []});
    await tester.pump();

    wsClient.pushMessage({'reps': 3, 'form_status': 'good', 'violations': []});
    await tester.pump();

    // HUD should display 3.
    expect(find.text('3'), findsOneWidget);

    // Voice should have spoken each rep number.
    expect(voice.spoken, containsAllInOrder(['one', 'two', 'three']));

    // Haptic should have fired for every rep.
    expect(haptic.impactCount, equals(3));

    // Tap Done — enabled now that reps > 0.
    await tester.tap(find.text('Done'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400)); // nav animation

    expect(poppedResult, isNotNull);
    expect(poppedResult!.reps, equals(3));
  });

  testWidgets('voiceEnabled=false produces no speaks', (tester) async {
    SharedPreferences.setMockInitialValues({'ai_cam.voice_enabled': false});

    final voice = FakeVoiceEngine();
    final wsClient = FakePoseWsClient();
    final frameSource = ReplayFrameSource(frames: [_makeSyntheticJpeg()]);

    await tester.pumpWidget(
      MaterialApp(
        home: AiCameraScreen(
          wsUrl: 'ws://test',
          workoutToken: 'tok',
          exerciseKey: 'squat',
          exerciseName: 'Squat',
          frameSource: frameSource,
          poseWsClient: wsClient,
          voiceEngine: voice,
        ),
      ),
    );

    await _pumpBootstrap(tester);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    wsClient.pushMessage({'reps': 1, 'form_status': 'good', 'violations': []});
    await tester.pump();

    expect(voice.spoken, isEmpty);
  });

  testWidgets('jumped rep messages announce every missed rep', (tester) async {
    final voice = FakeVoiceEngine();
    final haptic = FakeHapticEngine();
    final wsClient = FakePoseWsClient();
    final frameSource = ReplayFrameSource(frames: [_makeSyntheticJpeg()]);

    AiCameraSessionResult? poppedResult;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => ElevatedButton(
            onPressed: () async {
              poppedResult = await Navigator.push<AiCameraSessionResult>(
                ctx,
                MaterialPageRoute(
                  builder: (_) => AiCameraScreen(
                    wsUrl: 'ws://test-host/ws',
                    workoutToken: 'fake-token',
                    exerciseKey: 'pushup',
                    exerciseName: 'Push-up',
                    frameSource: frameSource,
                    poseWsClient: wsClient,
                    voiceEngine: voice,
                    hapticEngine: haptic,
                  ),
                ),
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await _pumpBootstrap(tester);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    wsClient.pushMessage({'reps': 3, 'form_status': 'good', 'violations': []});
    await tester.pump();

    expect(find.text('3'), findsOneWidget);
    expect(voice.spoken, containsAllInOrder(['one', 'two', 'three']));
    expect(haptic.impactCount, equals(3));

    await tester.tap(find.text('Done'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(poppedResult, isNotNull);
    expect(poppedResult!.reps, equals(3));
    expect(
      poppedResult!.timeline.map((entry) => entry['rep']),
      equals([1, 2, 3]),
    );
  });

  testWidgets('settings icon is Icons.settings with tooltip', (tester) async {
    final wsClient = FakePoseWsClient();
    final frameSource = ReplayFrameSource(frames: [_makeSyntheticJpeg()]);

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

    // The gear icon (Icons.settings) must be present.
    expect(find.byIcon(Icons.settings), findsOneWidget);

    // Tooltip wraps the settings button.
    final tooltip = tester.widget<Tooltip>(
      find.ancestor(
        of: find.byIcon(Icons.settings),
        matching: find.byType(Tooltip),
      ),
    );
    expect(tooltip.message, equals('AI camera settings'));
  });

  testWidgets('Stop button pops screen', (tester) async {
    bool popped = false;
    final wsClient = FakePoseWsClient();
    final frameSource = ReplayFrameSource(frames: [_makeSyntheticJpeg()]);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => ElevatedButton(
            onPressed: () async {
              await Navigator.push(
                ctx,
                MaterialPageRoute(
                  builder: (_) => AiCameraScreen(
                    wsUrl: 'ws://test',
                    workoutToken: 'tok',
                    exerciseKey: 'pushup',
                    exerciseName: 'Push-up',
                    frameSource: frameSource,
                    poseWsClient: wsClient,
                  ),
                ),
              );
              popped = true;
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await _pumpBootstrap(tester);

    await tester.tap(find.text('Stop'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(popped, isTrue);
  });
}
