# AI Camera Pipeline — Test Harness

Run all tests from `simplicity_mobile/`:

```
flutter test
```

Run a single suite:

```
flutter test test/services/ai_feedback_controller_test.dart
```

---

## Architecture

Four narrow interfaces decouple the AI camera pipeline from hardware:

| Interface | Live impl | Fake impl | Controls |
|---|---|---|---|
| `FrameSource` | `LiveCameraFrameSource` | `ReplayFrameSource` | Camera + JPEG encoding |
| `PoseWsClient` | `LivePoseWsClient` | `FakePoseWsClient` | WebSocket connection |
| `VoiceEngine` | `FlutterTtsVoiceEngine` | `FakeVoiceEngine` | Text-to-speech |
| `HapticEngine` | `LiveHapticEngine` | `FakeHapticEngine` | Device haptics |

`AiCameraScreen` accepts all four via optional constructor params.  
`AiFeedbackController` accepts `VoiceEngine` and `HapticEngine`.

In tests, inject the fakes. In production, leave the params null and the screen creates the live implementations automatically.

---

## Test suites

| File | What it covers |
|---|---|
| `test/utils/ai_exercise_mapper_test.dart` | Name → AI key mapping, unsupported exercises |
| `test/services/ai_feedback_controller_test.dart` | Rep count speech, cue debounce, voice/haptic toggles, init-race fix |
| `test/services/ai_camera_settings_test.dart` | SharedPreferences save/load round-trip, defaults, missing-key resilience |
| `test/services/ai_frame_encoder_test.dart` | JPEG header validity, rotation, aspect-preserve resize |
| `test/screens/ai_camera_screen_integration_test.dart` | Full widget pump: reps → HUD + voice + haptic, Done pops result |
| `test/screens/ai_camera_reconnect_test.dart` | Disconnect banner, 3-attempt exhaustion, 4401 auth hard-fail |

---

## Adding a new test case

1. Pick the right suite (or add a new file in the appropriate `test/` subdirectory).
2. Inject `FakeVoiceEngine`, `FakeHapticEngine`, `ReplayFrameSource`, `FakePoseWsClient` as needed.
3. For widget tests, call `SharedPreferences.setMockInitialValues({})` in `setUp`.
4. Push server messages with `fakePoseWsClient.pushMessage({...})`.
5. Advance timers with `await tester.pump(Duration(seconds: N))`.

---

## Fixtures

`test/fixtures/ws_scripts/` — JSON arrays of server response sequences.  
Each entry matches the server schema:  
`{reps, form_status, violations[], overlay_jpeg?}`

Load in tests with `dart:convert` + `rootBundle` or embed inline.
