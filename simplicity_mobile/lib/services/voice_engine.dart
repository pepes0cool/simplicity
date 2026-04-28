import 'dart:io';

import 'package:flutter_tts/flutter_tts.dart';

/// Narrow interface around text-to-speech so tests can inject a fake.
abstract class VoiceEngine {
  Future<void> init();

  /// Speak [text], queuing it after any in-progress speech.
  Future<void> speak(String text);

  /// Speak [text], interrupting any in-progress speech first.
  Future<void> speakInterrupt(String text);

  Future<void> stop();

  /// True after [init] completes successfully; false if TTS engine missing.
  bool get isAvailable;
}

/// Production implementation backed by flutter_tts.
class FlutterTtsVoiceEngine implements VoiceEngine {
  final FlutterTts _tts = FlutterTts();
  bool _available = false;

  @override
  Future<void> init() async {
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.55);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      // Android default queue mode is QUEUE_FLUSH which cancels the previous
      // utterance on every speak() call. Switching to QUEUE_ADD lets rep
      // counts queue up naturally ("one", "two", "three") without each one
      // cancelling the previous.
      if (Platform.isAndroid) {
        await _tts.setQueueMode(1); // TtsQueueMode.ADD
      }
      _available = true;
    } catch (_) {
      _available = false;
    }
  }

  @override
  bool get isAvailable => _available;

  @override
  Future<void> speak(String text) async {
    if (!_available) return;
    try {
      await _tts.speak(text);
    } catch (_) {}
  }

  @override
  Future<void> speakInterrupt(String text) async {
    if (!_available) return;
    try {
      await _tts.stop();
      await _tts.speak(text);
    } catch (_) {}
  }

  @override
  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}

/// Test double — records every speak() call, never touches real TTS.
class FakeVoiceEngine implements VoiceEngine {
  final Duration initDelay;
  bool _available;
  bool _initCalled = false;

  final List<String> spoken = [];

  FakeVoiceEngine({
    this.initDelay = Duration.zero,
    bool available = true,
  }) : _available = available;

  bool get initWasCalled => _initCalled;

  /// Override availability after construction (e.g. simulate missing TTS engine).
  set available(bool v) => _available = v;

  @override
  Future<void> init() async {
    _initCalled = true;
    if (initDelay > Duration.zero) await Future<void>.delayed(initDelay);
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
