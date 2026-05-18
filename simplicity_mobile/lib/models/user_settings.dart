class UserSettings {
  final int userId;
  final String language;
  final String theme;
  final String unitSystem;
  final bool pushNotificationsEnabled;
  final bool nearbyDiscoverable;
  final bool publicProfile;
  final bool showWorkoutStats;
  final bool showNutritionStats;
  final int workoutSessionsPerWeek;
  final int preferredWorkoutDurationMinutes;

  const UserSettings({
    required this.userId,
    required this.language,
    required this.theme,
    required this.unitSystem,
    required this.pushNotificationsEnabled,
    required this.nearbyDiscoverable,
    required this.publicProfile,
    required this.showWorkoutStats,
    required this.showNutritionStats,
    required this.workoutSessionsPerWeek,
    required this.preferredWorkoutDurationMinutes,
  });

  factory UserSettings.fromMap(Map<String, dynamic> map) {
    return UserSettings(
      userId: map['user_id'] ?? 0,
      language: map['language'] ?? 'en',
      theme: map['theme'] ?? 'system',
      unitSystem: map['unit_system'] ?? 'metric',
      pushNotificationsEnabled: map['push_notifications_enabled'] ?? true,
      nearbyDiscoverable: map['nearby_discoverable'] ?? true,
      publicProfile: map['public_profile'] ?? true,
      showWorkoutStats: map['show_workout_stats'] ?? true,
      showNutritionStats: map['show_nutrition_stats'] ?? true,
      workoutSessionsPerWeek: map['workout_sessions_per_week'] ?? 3,
      preferredWorkoutDurationMinutes:
          map['preferred_workout_duration_minutes'] ?? 45,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'language': language,
      'theme': theme,
      'unit_system': unitSystem,
      'push_notifications_enabled': pushNotificationsEnabled,
      'nearby_discoverable': nearbyDiscoverable,
      'public_profile': publicProfile,
      'show_workout_stats': showWorkoutStats,
      'show_nutrition_stats': showNutritionStats,
      'workout_sessions_per_week': workoutSessionsPerWeek,
      'preferred_workout_duration_minutes': preferredWorkoutDurationMinutes,
    };
  }

  UserSettings copyWith({
    String? language,
    String? theme,
    String? unitSystem,
    bool? pushNotificationsEnabled,
    bool? nearbyDiscoverable,
    bool? publicProfile,
    bool? showWorkoutStats,
    bool? showNutritionStats,
    int? workoutSessionsPerWeek,
    int? preferredWorkoutDurationMinutes,
  }) {
    return UserSettings(
      userId: userId,
      language: language ?? this.language,
      theme: theme ?? this.theme,
      unitSystem: unitSystem ?? this.unitSystem,
      pushNotificationsEnabled:
          pushNotificationsEnabled ?? this.pushNotificationsEnabled,
      nearbyDiscoverable: nearbyDiscoverable ?? this.nearbyDiscoverable,
      publicProfile: publicProfile ?? this.publicProfile,
      showWorkoutStats: showWorkoutStats ?? this.showWorkoutStats,
      showNutritionStats: showNutritionStats ?? this.showNutritionStats,
      workoutSessionsPerWeek:
          workoutSessionsPerWeek ?? this.workoutSessionsPerWeek,
      preferredWorkoutDurationMinutes:
          preferredWorkoutDurationMinutes ??
          this.preferredWorkoutDurationMinutes,
    );
  }
}
