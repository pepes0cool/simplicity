class PublicUserProfile {
  final int userId;
  final bool isPrivate;
  final String firstName;
  final String lastName;
  final String displayName;
  final String avatarUrl;
  final String role;
  final List<String> goals;
  final String connectionStatus;
  final String connectionType;
  final PublicProfileForum? forum;
  final PublicProfileWorkout? workoutStats;
  final PublicProfileNutrition? nutrition;

  const PublicUserProfile({
    required this.userId,
    required this.isPrivate,
    required this.firstName,
    required this.lastName,
    required this.displayName,
    required this.avatarUrl,
    required this.role,
    required this.goals,
    required this.connectionStatus,
    required this.connectionType,
    this.forum,
    this.workoutStats,
    this.nutrition,
  });

  factory PublicUserProfile.fromMap(Map<String, dynamic> map) {
    final forumMap = map['forum'] as Map<String, dynamic>?;
    final workoutMap = map['workout_stats'] as Map<String, dynamic>?;
    final nutritionMap = map['nutrition'] as Map<String, dynamic>?;

    final goalsRaw = map['goals'] as List<dynamic>? ?? const [];
    final goals = goalsRaw.map((e) => e.toString()).toList();

    return PublicUserProfile(
      userId: map['user_id'] ?? 0,
      isPrivate: map['is_private'] ?? false,
      firstName: map['first_name'] ?? '',
      lastName: map['last_name'] ?? '',
      displayName: map['display_name'] ?? '',
      avatarUrl: map['avatar_url'] ?? '',
      role: map['role'] ?? '',
      goals: goals,
      connectionStatus: map['connection_status'] ?? 'NONE',
      connectionType: map['connection_type'] ?? '',
      forum: forumMap != null ? PublicProfileForum.fromMap(forumMap) : null,
      workoutStats: workoutMap != null
          ? PublicProfileWorkout.fromMap(workoutMap)
          : null,
      nutrition: nutritionMap != null
          ? PublicProfileNutrition.fromMap(nutritionMap)
          : null,
    );
  }

  bool get isConnectable => connectionStatus == 'NONE';
  bool get isConnected => connectionStatus == 'ACTIVE';
  bool get isPendingOutgoing => connectionStatus == 'PENDING_OUTGOING';
  bool get isPendingIncoming => connectionStatus == 'PENDING_INCOMING';
}

class PublicProfileForum {
  final int postCount;
  final int commentCount;
  final String latestPostTitle;
  final String latestPostAt;

  const PublicProfileForum({
    required this.postCount,
    required this.commentCount,
    required this.latestPostTitle,
    required this.latestPostAt,
  });

  factory PublicProfileForum.fromMap(Map<String, dynamic> map) {
    return PublicProfileForum(
      postCount: map['post_count'] ?? 0,
      commentCount: map['comment_count'] ?? 0,
      latestPostTitle: map['latest_post_title'] ?? '',
      latestPostAt: map['latest_post_at'] ?? '',
    );
  }
}

class PublicProfileWorkout {
  final int totalSessions;
  final String lastWorkoutAt;
  final double totalCaloriesBurned;

  const PublicProfileWorkout({
    required this.totalSessions,
    required this.lastWorkoutAt,
    required this.totalCaloriesBurned,
  });

  factory PublicProfileWorkout.fromMap(Map<String, dynamic> map) {
    return PublicProfileWorkout(
      totalSessions: map['total_sessions'] ?? 0,
      lastWorkoutAt: map['last_workout_at'] ?? '',
      totalCaloriesBurned: (map['total_calories_burned'] ?? 0.0).toDouble(),
    );
  }
}

class PublicProfileNutrition {
  final String latestMealPlanTitle;
  final String latestMealPlanAt;
  final int loggedDays;
  final double averageCalories;

  const PublicProfileNutrition({
    required this.latestMealPlanTitle,
    required this.latestMealPlanAt,
    required this.loggedDays,
    required this.averageCalories,
  });

  factory PublicProfileNutrition.fromMap(Map<String, dynamic> map) {
    return PublicProfileNutrition(
      latestMealPlanTitle: map['latest_meal_plan_title'] ?? '',
      latestMealPlanAt: map['latest_meal_plan_at'] ?? '',
      loggedDays: map['logged_days'] ?? 0,
      averageCalories: (map['average_calories'] ?? 0.0).toDouble(),
    );
  }
}
