import 'dart:async';

import 'haptic_engine.dart';
import 'voice_engine.dart';

class AiFeedbackController {
  static const _cueDebounce = Duration(seconds: 2);
  static const _maxCueChars = 40;
  static const _numberWords = [
    'zero',
    'one',
    'two',
    'three',
    'four',
    'five',
    'six',
    'seven',
    'eight',
    'nine',
    'ten',
    'eleven',
    'twelve',
    'thirteen',
    'fourteen',
    'fifteen',
    'sixteen',
    'seventeen',
    'eighteen',
    'nineteen',
    'twenty',
  ];

  final VoiceEngine _voice;
  final HapticEngine _haptic;
  bool _voiceEnabled;
  bool _hapticEnabled;
  bool _disposed = false;

  String? _lastCueText;
  DateTime? _lastCueAt;

  // Memoised init future — guarantees a single concurrent init regardless of
  // how many callers race to speak before init completes. This was the root
  // cause of silent voice on real device: unawaited init in bootstrap + first
  // rep arriving before init finished → two concurrent FlutterTts.setLanguage
  // calls → TTS engine in undefined state → _ready stayed false forever.
  Future<void>? _initFuture;

  AiFeedbackController({
    required bool voiceEnabled,
    required bool hapticEnabled,
    VoiceEngine? voiceEngine,
    HapticEngine? hapticEngine,
  })  : _voiceEnabled = voiceEnabled,
        _hapticEnabled = hapticEnabled,
        _voice = voiceEngine ?? FlutterTtsVoiceEngine(),
        _haptic = hapticEngine ?? const LiveHapticEngine();

  bool get voiceEnabled => _voiceEnabled;
  bool get hapticEnabled => _hapticEnabled;

  /// Pre-warm TTS engine. Idempotent — safe to call unawaited from bootstrap.
  Future<void> init() {
    return _initFuture ??= _voice.init();
  }

  void updateToggles({bool? voice, bool? haptic}) {
    if (voice != null) _voiceEnabled = voice;
    if (haptic != null) _hapticEnabled = haptic;
  }

  Future<void> onRep(int repCount) async {
    if (_disposed) return;
    if (_hapticEnabled) {
      unawaited(_haptic.lightImpact());
    }
    if (_voiceEnabled) {
      // Await the memoised init — no-op after first successful init.
      await init();
      if (_voice.isAvailable) {
        // Use speak() (queue mode) so rapid reps line up as "one two three"
        // rather than each cancelling the previous.
        await _voice.speak(_repWord(repCount));
      }
    }
  }

  Future<void> onCue(String text) async {
    if (_disposed || !_voiceEnabled) return;
    final trimmed = _truncateCue(text);
    if (trimmed.isEmpty) return;

    final now = DateTime.now();
    final last = _lastCueAt;
    if (_lastCueText == trimmed &&
        last != null &&
        now.difference(last) < _cueDebounce) {
      return;
    }
    _lastCueText = trimmed;
    _lastCueAt = now;

    await init();
    if (_voice.isAvailable) {
      // speakInterrupt for cues: interrupts queued rep counts so the form
      // correction is heard immediately.
      await _voice.speakInterrupt(trimmed);
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    await _voice.stop();
  }

  String _repWord(int n) {
    if (n >= 0 && n < _numberWords.length) return _numberWords[n];
    return n.toString();
  }

  String _truncateCue(String raw) {
    final cleaned = raw.replaceAll('_', ' ').trim();
    if (cleaned.length <= _maxCueChars) return cleaned;
    final cut = cleaned.substring(0, _maxCueChars);
    final lastSpace = cut.lastIndexOf(' ');
    return lastSpace > 10 ? cut.substring(0, lastSpace) : cut;
  }
}
