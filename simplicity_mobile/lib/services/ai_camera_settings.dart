import 'package:shared_preferences/shared_preferences.dart';

class AiCameraSettings {
  static const _kVoice = 'ai_cam.voice_enabled';
  static const _kHaptic = 'ai_cam.haptic_enabled';
  static const _kOverlay = 'ai_cam.overlay_enabled';

  final bool voiceEnabled;
  final bool hapticEnabled;
  final bool overlayEnabled;

  const AiCameraSettings({
    required this.voiceEnabled,
    required this.hapticEnabled,
    required this.overlayEnabled,
  });

  const AiCameraSettings.defaults()
      : voiceEnabled = true,
        hapticEnabled = true,
        overlayEnabled = true;

  AiCameraSettings copyWith({
    bool? voiceEnabled,
    bool? hapticEnabled,
    bool? overlayEnabled,
  }) {
    return AiCameraSettings(
      voiceEnabled: voiceEnabled ?? this.voiceEnabled,
      hapticEnabled: hapticEnabled ?? this.hapticEnabled,
      overlayEnabled: overlayEnabled ?? this.overlayEnabled,
    );
  }

  static Future<AiCameraSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return AiCameraSettings(
      voiceEnabled: prefs.getBool(_kVoice) ?? true,
      hapticEnabled: prefs.getBool(_kHaptic) ?? true,
      overlayEnabled: prefs.getBool(_kOverlay) ?? true,
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kVoice, voiceEnabled);
    await prefs.setBool(_kHaptic, hapticEnabled);
    await prefs.setBool(_kOverlay, overlayEnabled);
  }
}
