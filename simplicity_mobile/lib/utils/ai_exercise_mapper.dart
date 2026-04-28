/// Maps a user-facing exercise name to the AI pose-tracking key supported by
/// the Workout-tracking service.
///
/// The AI service only supports four exercises: `squat`, `pushup`,
/// `bicep_curl`, `pullup`. Exercise names in the main DB are more varied
/// (e.g. "Barbell Back Squat", "Push-up", "Dumbbell Bicep Curl"). This mapper
/// uses lightweight keyword matching on a normalized form of the name so we
/// do not need to touch the DB schema.
///
/// Returns `null` when the exercise is not supported by the AI service —
/// callers should hide or disable the "AI Camera Check" entry point.
library;

class AiExerciseMapper {
  static const List<String> supportedKeys = [
    'squat',
    'pushup',
    'bicep_curl',
    'pullup',
  ];

  /// Normalizes [name] to the matching AI key, or `null` when unsupported.
  static String? mapToAiKey(String? name) {
    if (name == null) return null;
    final normalized = _normalize(name);
    if (normalized.isEmpty) return null;

    // Order matters: check more specific patterns before generic ones so that
    // e.g. "pull-up" wins over the weaker "pull" substring inside "pullover".
    if (_containsAny(normalized, const ['pushup', 'push up'])) {
      return 'pushup';
    }
    if (_containsAny(normalized, const ['pullup', 'pull up', 'chin up', 'chinup'])) {
      return 'pullup';
    }
    if (_containsAny(normalized, const ['bicep curl', 'biceps curl', 'dumbbell curl', 'barbell curl', 'arm curl'])) {
      return 'bicep_curl';
    }
    // "squat" catches "back squat", "front squat", "goblet squat", etc.
    // Explicitly reject squat variants we don't yet support well on AI:
    // pistol squat & jump squat are still squats for rep counting, so allow.
    if (normalized.contains('squat')) {
      return 'squat';
    }
    return null;
  }

  /// Whether [name] has an AI-supported counterpart.
  static bool isSupported(String? name) => mapToAiKey(name) != null;

  static String _normalize(String name) {
    final lower = name.toLowerCase().trim();
    // Replace dashes/underscores with spaces so "push-up" → "push up".
    final spaced = lower.replaceAll(RegExp(r'[-_]+'), ' ');
    // Collapse extra whitespace.
    return spaced.replaceAll(RegExp(r'\s+'), ' ');
  }

  static bool _containsAny(String haystack, List<String> needles) {
    for (final needle in needles) {
      if (haystack.contains(needle)) return true;
    }
    return false;
  }
}
