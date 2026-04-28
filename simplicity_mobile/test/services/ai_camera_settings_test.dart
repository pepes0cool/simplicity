import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simplicity_mobile/services/ai_camera_settings.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AiCameraSettings defaults', () {
    test('first load returns all true', () async {
      final s = await AiCameraSettings.load();
      expect(s.voiceEnabled, isTrue);
      expect(s.hapticEnabled, isTrue);
      expect(s.overlayEnabled, isTrue);
    });

    test('AiCameraSettings.defaults() matches load() with empty prefs',
        () async {
      const defaults = AiCameraSettings.defaults();
      final loaded = await AiCameraSettings.load();
      expect(loaded.voiceEnabled, defaults.voiceEnabled);
      expect(loaded.hapticEnabled, defaults.hapticEnabled);
      expect(loaded.overlayEnabled, defaults.overlayEnabled);
    });
  });

  group('AiCameraSettings save/load round-trip', () {
    test('saves and reloads modified values', () async {
      const modified = AiCameraSettings(
        voiceEnabled: false,
        hapticEnabled: true,
        overlayEnabled: false,
      );
      await modified.save();

      final reloaded = await AiCameraSettings.load();
      expect(reloaded.voiceEnabled, isFalse);
      expect(reloaded.hapticEnabled, isTrue);
      expect(reloaded.overlayEnabled, isFalse);
    });

    test('all false round-trips correctly', () async {
      const allOff = AiCameraSettings(
        voiceEnabled: false,
        hapticEnabled: false,
        overlayEnabled: false,
      );
      await allOff.save();

      final reloaded = await AiCameraSettings.load();
      expect(reloaded.voiceEnabled, isFalse);
      expect(reloaded.hapticEnabled, isFalse);
      expect(reloaded.overlayEnabled, isFalse);
    });
  });

  group('AiCameraSettings resilience', () {
    test('missing voice key falls back to true', () async {
      SharedPreferences.setMockInitialValues({
        'ai_cam.haptic_enabled': false,
        'ai_cam.overlay_enabled': false,
      });
      final s = await AiCameraSettings.load();
      expect(s.voiceEnabled, isTrue);
      expect(s.hapticEnabled, isFalse);
      expect(s.overlayEnabled, isFalse);
    });

    test('missing all keys returns all-true defaults', () async {
      SharedPreferences.setMockInitialValues({});
      final s = await AiCameraSettings.load();
      expect(s.voiceEnabled, isTrue);
      expect(s.hapticEnabled, isTrue);
      expect(s.overlayEnabled, isTrue);
    });
  });

  group('AiCameraSettings copyWith', () {
    test('only specified fields change', () {
      const base = AiCameraSettings(
        voiceEnabled: true,
        hapticEnabled: true,
        overlayEnabled: true,
      );
      final copy = base.copyWith(voiceEnabled: false);
      expect(copy.voiceEnabled, isFalse);
      expect(copy.hapticEnabled, isTrue);
      expect(copy.overlayEnabled, isTrue);
    });
  });
}
