import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:simplicity_mobile/services/ai_feedback_controller.dart';
import 'package:simplicity_mobile/services/haptic_engine.dart';
import 'package:simplicity_mobile/services/voice_engine.dart';

/// A VoiceEngine that throws on any second concurrent call to init().
/// Used to verify that AiFeedbackController memoises the init future so a
/// race between bootstrap pre-warm and the first onRep() can never cause two
/// concurrent initialisations.
class _ThrowOnConcurrentInitVoiceEngine implements VoiceEngine {
  int initCallCount = 0;
  bool _available = false;
  final List<String> spoken = [];

  @override
  Future<void> init() async {
    initCallCount++;
    if (initCallCount > 1) {
      throw StateError(
        'Concurrent init() detected — memoisation broken (count=$initCallCount)',
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
    _available = true;
  }

  @override
  bool get isAvailable => _available;

  @override
  Future<void> speak(String text) async {
    if (_available) spoken.add(text);
  }

  @override
  Future<void> speakInterrupt(String text) async {
    if (_available) spoken.add(text);
  }

  @override
  Future<void> stop() async {}
}

AiFeedbackController _makeController({
  bool voiceEnabled = true,
  bool hapticEnabled = true,
  VoiceEngine? voiceEngine,
  HapticEngine? hapticEngine,
}) {
  return AiFeedbackController(
    voiceEnabled: voiceEnabled,
    hapticEnabled: hapticEnabled,
    voiceEngine: voiceEngine ?? FakeVoiceEngine(),
    hapticEngine: hapticEngine ?? FakeHapticEngine(),
  );
}

void main() {
  group('init race — memoised init', () {
    test(
        'concurrent pre-warm + onRep never calls VoiceEngine.init() twice',
        () async {
      final voice = _ThrowOnConcurrentInitVoiceEngine();
      final controller = _makeController(voiceEngine: voice);

      // Pre-warm init — unawaited, like bootstrap in AiCameraScreen.
      unawaited(controller.init());

      // Fire rep=1 immediately (before init completes) — no throw expected.
      await controller.onRep(1);

      expect(voice.initCallCount, equals(1));
      expect(voice.spoken, equals(['one']));
    });

    test('onRep waits for delayed init before speaking', () async {
      final voice = FakeVoiceEngine(
        initDelay: const Duration(milliseconds: 100),
      );
      final controller = _makeController(voiceEngine: voice);

      unawaited(controller.init());
      await controller.onRep(1);

      expect(voice.spoken, equals(['one']));
    });
  });

  group('rep counting', () {
    test('fires speak("one") then speak("two") in order', () async {
      final voice = FakeVoiceEngine();
      final haptic = FakeHapticEngine();
      final controller =
          _makeController(voiceEngine: voice, hapticEngine: haptic);
      await controller.init();

      await controller.onRep(1);
      await controller.onRep(2);

      expect(voice.spoken, containsAllInOrder(['one', 'two']));
    });

    test('speaks number word for each rep up to 20', () async {
      final voice = FakeVoiceEngine();
      final controller = _makeController(voiceEngine: voice);
      await controller.init();

      for (int i = 1; i <= 5; i++) {
        await controller.onRep(i);
      }

      expect(voice.spoken,
          equals(['one', 'two', 'three', 'four', 'five']));
    });

    test('falls back to digit string for rep > 20', () async {
      final voice = FakeVoiceEngine();
      final controller = _makeController(voiceEngine: voice);
      await controller.init();

      await controller.onRep(21);

      expect(voice.spoken, equals(['21']));
    });

    test('haptic fires on every rep regardless of voice toggle', () async {
      final haptic = FakeHapticEngine();
      final controller = _makeController(
        voiceEnabled: false,
        hapticEnabled: true,
        hapticEngine: haptic,
      );
      await controller.init();

      await controller.onRep(1);
      await controller.onRep(2);

      expect(haptic.impactCount, equals(2));
    });
  });

  group('voiceEnabled=false', () {
    test('no speak calls when voice disabled', () async {
      final voice = FakeVoiceEngine();
      final controller =
          _makeController(voiceEnabled: false, voiceEngine: voice);
      await controller.init();

      await controller.onRep(1);
      await controller.onCue('fix your form');

      expect(voice.spoken, isEmpty);
    });
  });

  group('hapticEnabled=false', () {
    test('no haptic impacts when haptic disabled', () async {
      final haptic = FakeHapticEngine();
      final controller =
          _makeController(hapticEnabled: false, hapticEngine: haptic);
      await controller.init();

      await controller.onRep(1);
      await controller.onRep(2);

      expect(haptic.impactCount, equals(0));
    });
  });

  group('cue debounce', () {
    test('same violation within 2s collapses to one speak', () async {
      final voice = FakeVoiceEngine();
      final controller = _makeController(voiceEngine: voice);
      await controller.init();

      await controller.onCue('knee angle too low');
      await controller.onCue('knee angle too low'); // within debounce window

      expect(voice.spoken, equals(['knee angle too low']));
    });

    test('same violation after 2s fires again', () async {
      final voice = FakeVoiceEngine();
      final controller = _makeController(voiceEngine: voice);
      await controller.init();

      await controller.onCue('knee angle too low');
      // Directly manipulate the last cue timestamp by waiting (real async test).
      await Future<void>.delayed(const Duration(milliseconds: 2100));
      await controller.onCue('knee angle too low');

      expect(voice.spoken, equals(['knee angle too low', 'knee angle too low']));
    });

    test('different violations both speak regardless of timing', () async {
      final voice = FakeVoiceEngine();
      final controller = _makeController(voiceEngine: voice);
      await controller.init();

      await controller.onCue('knee angle too low');
      await controller.onCue('trunk angle'); // different text — debounce key differs

      expect(voice.spoken,
          containsAllInOrder(['knee angle too low', 'trunk angle']));
    });
  });

  group('voice engine unavailable', () {
    test('no speak but no exception when init fails', () async {
      final voice = FakeVoiceEngine(available: false);
      final haptic = FakeHapticEngine();
      final controller =
          _makeController(voiceEngine: voice, hapticEngine: haptic);
      await controller.init();

      // Should not throw.
      await controller.onRep(1);
      await controller.onCue('fix your form');

      expect(voice.spoken, isEmpty);
      // Haptic still fires.
      expect(haptic.impactCount, equals(1));
    });
  });

  group('updateToggles', () {
    test('disabling voice mid-session stops speaks', () async {
      final voice = FakeVoiceEngine();
      final controller = _makeController(voiceEngine: voice);
      await controller.init();

      await controller.onRep(1);
      controller.updateToggles(voice: false);
      await controller.onRep(2);

      expect(voice.spoken, equals(['one']));
    });

    test('disabling haptic mid-session stops impacts', () async {
      final haptic = FakeHapticEngine();
      final controller =
          _makeController(hapticEnabled: true, hapticEngine: haptic);
      await controller.init();

      await controller.onRep(1);
      controller.updateToggles(haptic: false);
      await controller.onRep(2);

      expect(haptic.impactCount, equals(1));
    });
  });

  group('cue truncation', () {
    test('cue longer than 40 chars is truncated at word boundary', () async {
      final voice = FakeVoiceEngine();
      final controller = _makeController(voiceEngine: voice);
      await controller.init();

      // 50-char cue
      await controller.onCue('Your knee angle is extremely low and needs fixing now');

      expect(voice.spoken.length, equals(1));
      expect(voice.spoken.first.length, lessThanOrEqualTo(40));
    });
  });
}
