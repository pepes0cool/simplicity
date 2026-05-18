/// Models for the backend AI plan API.
///
/// These are **separate** from the local [AiPlan] / [AiPlanFactory] classes
/// that live in `models/ai_plan.dart`. The local models are generated
/// client-side from profile data; the backend models are deserialized from
/// the REST API responses defined by the `/api/ai/plans/*` endpoints.
///
/// Parsing is intentionally tolerant:
///   • Fields may be missing or null without throwing.
///   • Both direct responses and `{"data": {...}}` wrapped responses are
///     unwrapped transparently.
///   • All numeric fields accept both int and double JSON values.
library;

/// Daily macro / calorie targets returned by the backend.
class AiPlanDailyTargets {
  final int calories;
  final double proteinG;
  final double carbsG;
  final double fatG;

  const AiPlanDailyTargets({
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });

  factory AiPlanDailyTargets.fromMap(Map<String, dynamic> map) {
    return AiPlanDailyTargets(
      calories: _parseInt(map['calories']) ?? 0,
      proteinG: _parseDouble(map['protein_g']) ?? 0,
      carbsG: _parseDouble(map['carbs_g']) ?? 0,
      fatG: _parseDouble(map['fat_g']) ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
    'calories': calories,
    'protein_g': proteinG,
    'carbs_g': carbsG,
    'fat_g': fatG,
  };
}

class AiPlanSummary {
  final int id;
  final String title;
  final String summary;
  final String status;
  final String source;
  final bool isCurrent;
  final bool isRecommended;
  final String primaryGoal;
  final int sessionsPerWeek;
  final DateTime startDate;
  final DateTime endDate;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? archivedAt;
  final DateTime? archiveExpiresAt;
  final int? replacedByPlanId;

  const AiPlanSummary({
    required this.id,
    required this.title,
    required this.summary,
    required this.status,
    required this.source,
    required this.isCurrent,
    required this.isRecommended,
    required this.primaryGoal,
    required this.sessionsPerWeek,
    required this.startDate,
    required this.endDate,
    required this.createdAt,
    required this.updatedAt,
    this.archivedAt,
    this.archiveExpiresAt,
    this.replacedByPlanId,
  });

  factory AiPlanSummary.fromMap(Map<String, dynamic> map) {
    return AiPlanSummary(
      id: _parseInt(map['id']) ?? 0,
      title: map['title']?.toString() ?? '',
      summary: map['summary']?.toString() ?? '',
      status: map['status']?.toString() ?? '',
      source: map['source']?.toString() ?? '',
      isCurrent: map['is_current'] == true,
      isRecommended: map['is_recommended'] == true,
      primaryGoal: map['primary_goal']?.toString() ?? '',
      sessionsPerWeek: _parseInt(map['sessions_per_week']) ?? 0,
      startDate: _parseDate(map['start_date']) ?? DateTime.now(),
      endDate:
          _parseDate(map['end_date']) ??
          DateTime.now().add(const Duration(days: 7)),
      createdAt: _parseDateTime(map['created_at']) ?? DateTime.now(),
      updatedAt: _parseDateTime(map['updated_at']) ?? DateTime.now(),
      archivedAt: _parseDateTime(map['archived_at']),
      archiveExpiresAt: _parseDateTime(map['archive_expires_at']),
      replacedByPlanId: _parseInt(map['replaced_by_plan_id']),
    );
  }
}

/// A single workout entry within a [AiPlanDay].
class AiPlanWorkout {
  /// Row id in the plan_day_workouts junction table.
  final int id;

  /// Id of the referenced workout entity.
  final int workoutId;

  final String title;
  final String category;
  final String difficulty;
  final int durationMin;
  final int caloriesBurned;

  const AiPlanWorkout({
    required this.id,
    required this.workoutId,
    required this.title,
    required this.category,
    required this.difficulty,
    required this.durationMin,
    required this.caloriesBurned,
  });

  factory AiPlanWorkout.fromMap(Map<String, dynamic> map) {
    return AiPlanWorkout(
      id: _parseInt(map['id']) ?? 0,
      workoutId: _parseInt(map['workout_id']) ?? 0,
      title: map['title']?.toString() ?? '',
      category: map['category']?.toString() ?? '',
      difficulty: map['difficulty']?.toString() ?? '',
      durationMin: _parseInt(map['duration_min']) ?? 0,
      caloriesBurned: _parseInt(map['calories_burned']) ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'workout_id': workoutId,
    'title': title,
    'category': category,
    'difficulty': difficulty,
    'duration_min': durationMin,
    'calories_burned': caloriesBurned,
  };

  AiPlanWorkout copyWith({
    int? id,
    int? workoutId,
    String? title,
    String? category,
    String? difficulty,
    int? durationMin,
    int? caloriesBurned,
  }) {
    return AiPlanWorkout(
      id: id ?? this.id,
      workoutId: workoutId ?? this.workoutId,
      title: title ?? this.title,
      category: category ?? this.category,
      difficulty: difficulty ?? this.difficulty,
      durationMin: durationMin ?? this.durationMin,
      caloriesBurned: caloriesBurned ?? this.caloriesBurned,
    );
  }
}

/// A single meal slot within a [AiPlanDay].
class AiPlanMeal {
  /// Row id in the plan_day_meals table.
  final int id;

  /// e.g. "BREAKFAST", "LUNCH", "DINNER", "SNACK"
  final String mealTime;

  /// Ordering within the day (1-indexed).
  final int orderNo;

  final int targetCalories;
  final double targetProteinG;
  final double targetCarbsG;
  final double targetFatG;

  final int? foodId;
  final String? foodName;

  const AiPlanMeal({
    required this.id,
    required this.mealTime,
    required this.orderNo,
    required this.targetCalories,
    required this.targetProteinG,
    required this.targetCarbsG,
    required this.targetFatG,
    this.foodId,
    this.foodName,
  });

  factory AiPlanMeal.fromMap(Map<String, dynamic> map) {
    return AiPlanMeal(
      id: _parseInt(map['id']) ?? 0,
      mealTime: map['meal_time']?.toString() ?? '',
      orderNo: _parseInt(map['order_no']) ?? 0,
      targetCalories: _parseInt(map['target_calories']) ?? 0,
      targetProteinG: _parseDouble(map['target_protein_g']) ?? 0,
      targetCarbsG: _parseDouble(map['target_carbs_g']) ?? 0,
      targetFatG: _parseDouble(map['target_fat_g']) ?? 0,
      foodId: _parseInt(map['food_id']),
      foodName: map['food_name']?.toString(),
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'meal_time': mealTime,
    'order_no': orderNo,
    'target_calories': targetCalories,
    'target_protein_g': targetProteinG,
    'target_carbs_g': targetCarbsG,
    'target_fat_g': targetFatG,
    if (foodId != null) 'food_id': foodId,
    if (foodName != null) 'food_name': foodName,
  };

  AiPlanMeal copyWith({
    int? id,
    String? mealTime,
    int? orderNo,
    int? targetCalories,
    double? targetProteinG,
    double? targetCarbsG,
    double? targetFatG,
    int? foodId,
    String? foodName,
    bool clearFood = false,
  }) {
    return AiPlanMeal(
      id: id ?? this.id,
      mealTime: mealTime ?? this.mealTime,
      orderNo: orderNo ?? this.orderNo,
      targetCalories: targetCalories ?? this.targetCalories,
      targetProteinG: targetProteinG ?? this.targetProteinG,
      targetCarbsG: targetCarbsG ?? this.targetCarbsG,
      targetFatG: targetFatG ?? this.targetFatG,
      foodId: clearFood ? null : (foodId ?? this.foodId),
      foodName: clearFood ? null : (foodName ?? this.foodName),
    );
  }
}

/// One calendar day within a [AiBackendPlan].
class AiPlanDay {
  final int id;
  final int dayNumber;
  final DateTime date;

  /// "WORKOUT" | "RECOVERY" | "REST"
  final String dayType;

  final String focus;
  final String notes;
  final AiPlanDailyTargets targets;

  /// Empty for recovery / rest days.
  final List<AiPlanWorkout> workouts;

  final List<AiPlanMeal> meals;

  const AiPlanDay({
    required this.id,
    required this.dayNumber,
    required this.date,
    required this.dayType,
    required this.focus,
    required this.notes,
    required this.targets,
    required this.workouts,
    required this.meals,
  });

  bool get isWorkoutDay => dayType == 'WORKOUT';
  bool get isRecoveryDay => dayType == 'RECOVERY';
  bool get isRestDay => dayType == 'REST';

  factory AiPlanDay.fromMap(Map<String, dynamic> map) {
    final rawWorkouts = map['workouts'];
    final List<AiPlanWorkout> workouts = rawWorkouts is List
        ? rawWorkouts
              .whereType<Map<String, dynamic>>()
              .map(AiPlanWorkout.fromMap)
              .toList()
        : const [];

    final rawMeals = map['meals'];
    final List<AiPlanMeal> meals = rawMeals is List
        ? rawMeals
              .whereType<Map<String, dynamic>>()
              .map(AiPlanMeal.fromMap)
              .toList()
        : const [];

    final rawTargets = map['targets'];
    final AiPlanDailyTargets targets = rawTargets is Map<String, dynamic>
        ? AiPlanDailyTargets.fromMap(rawTargets)
        : const AiPlanDailyTargets(
            calories: 0,
            proteinG: 0,
            carbsG: 0,
            fatG: 0,
          );

    return AiPlanDay(
      id: _parseInt(map['id']) ?? 0,
      dayNumber: _parseInt(map['day_number']) ?? 0,
      date: _parseDate(map['date']) ?? DateTime.now(),
      dayType: map['day_type']?.toString() ?? 'RECOVERY',
      focus: map['focus']?.toString() ?? '',
      notes: map['notes']?.toString() ?? '',
      targets: targets,
      workouts: workouts,
      meals: meals,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'day_number': dayNumber,
    'date': date.toIso8601String().substring(0, 10),
    'day_type': dayType,
    'focus': focus,
    'notes': notes,
    'targets': targets.toMap(),
    'workouts': workouts.map((w) => w.toMap()).toList(),
    'meals': meals.map((m) => m.toMap()).toList(),
  };

  AiPlanDay copyWith({
    int? id,
    int? dayNumber,
    DateTime? date,
    String? dayType,
    String? focus,
    String? notes,
    AiPlanDailyTargets? targets,
    List<AiPlanWorkout>? workouts,
    List<AiPlanMeal>? meals,
  }) {
    return AiPlanDay(
      id: id ?? this.id,
      dayNumber: dayNumber ?? this.dayNumber,
      date: date ?? this.date,
      dayType: dayType ?? this.dayType,
      focus: focus ?? this.focus,
      notes: notes ?? this.notes,
      targets: targets ?? this.targets,
      workouts: workouts ?? this.workouts,
      meals: meals ?? this.meals,
    );
  }
}

/// The full AI-generated plan returned by the backend.
///
/// Maps to the JSON contract described at `POST /api/ai/plans/generate`
/// and `GET /api/ai/plans/current`.
class AiBackendPlan {
  final int id;
  final int userId;
  final String title;
  final String summary;

  /// e.g. "ACTIVE" | "ARCHIVED"
  final String status;

  /// e.g. "RULE_BASED" | "AI"
  final String source;

  final bool isCurrent;
  final bool isRecommended;

  /// e.g. "WEIGHT_LOSS" | "MUSCLE_GAIN" | "GENERAL_FITNESS"
  final String primaryGoal;

  final int sessionsPerWeek;
  final DateTime startDate;
  final DateTime endDate;
  final AiPlanDailyTargets dailyTargets;
  final List<AiPlanDay> days;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? archivedAt;
  final DateTime? archiveExpiresAt;
  final int? replacedByPlanId;

  const AiBackendPlan({
    required this.id,
    required this.userId,
    required this.title,
    required this.summary,
    required this.status,
    required this.source,
    required this.isCurrent,
    required this.isRecommended,
    required this.primaryGoal,
    required this.sessionsPerWeek,
    required this.startDate,
    required this.endDate,
    required this.dailyTargets,
    required this.days,
    required this.createdAt,
    required this.updatedAt,
    this.archivedAt,
    this.archiveExpiresAt,
    this.replacedByPlanId,
  });

  /// Constructs a plan from the raw JSON map.
  ///
  /// Handles both direct payloads and `{"data": {...}}` wrapped responses so
  /// callers do not need to unwrap before calling this constructor.
  factory AiBackendPlan.fromMap(Map<String, dynamic> raw) {
    // Unwrap envelope: {data: {...}} → inner map, or use raw directly.
    final map = _unwrapData(raw);

    final rawDailyTargets = map['daily_targets'];
    final AiPlanDailyTargets dailyTargets =
        rawDailyTargets is Map<String, dynamic>
        ? AiPlanDailyTargets.fromMap(rawDailyTargets)
        : const AiPlanDailyTargets(
            calories: 0,
            proteinG: 0,
            carbsG: 0,
            fatG: 0,
          );

    final rawDays = map['days'];
    final List<AiPlanDay> days = rawDays is List
        ? rawDays
              .whereType<Map<String, dynamic>>()
              .map(AiPlanDay.fromMap)
              .toList()
        : const [];

    return AiBackendPlan(
      id: _parseInt(map['id']) ?? 0,
      userId: _parseInt(map['user_id']) ?? 0,
      title: map['title']?.toString() ?? '',
      summary: map['summary']?.toString() ?? '',
      status: map['status']?.toString() ?? '',
      source: map['source']?.toString() ?? '',
      isCurrent: map['is_current'] == true,
      isRecommended: map['is_recommended'] == true,
      primaryGoal: map['primary_goal']?.toString() ?? '',
      sessionsPerWeek: _parseInt(map['sessions_per_week']) ?? 0,
      startDate: _parseDate(map['start_date']) ?? DateTime.now(),
      endDate:
          _parseDate(map['end_date']) ??
          DateTime.now().add(const Duration(days: 7)),
      dailyTargets: dailyTargets,
      days: days,
      createdAt: _parseDateTime(map['created_at']) ?? DateTime.now(),
      updatedAt: _parseDateTime(map['updated_at']) ?? DateTime.now(),
      archivedAt: _parseDateTime(map['archived_at']),
      archiveExpiresAt: _parseDateTime(map['archive_expires_at']),
      replacedByPlanId: _parseInt(map['replaced_by_plan_id']),
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'user_id': userId,
    'title': title,
    'summary': summary,
    'status': status,
    'source': source,
    'is_current': isCurrent,
    'is_recommended': isRecommended,
    'primary_goal': primaryGoal,
    'sessions_per_week': sessionsPerWeek,
    'start_date': startDate.toIso8601String().substring(0, 10),
    'end_date': endDate.toIso8601String().substring(0, 10),
    'daily_targets': dailyTargets.toMap(),
    'days': days.map((d) => d.toMap()).toList(),
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
    if (archivedAt != null) 'archived_at': archivedAt!.toIso8601String(),
    if (archiveExpiresAt != null)
      'archive_expires_at': archiveExpiresAt!.toIso8601String(),
    if (replacedByPlanId != null) 'replaced_by_plan_id': replacedByPlanId,
  };
}

/// Optional preferences sent to the backend when generating / adjusting a plan.
class AiPlanPreferences {
  final DateTime? startDate;
  final String? primaryGoal;
  final int? sessionsPerWeek;
  final String? experience;
  final String? location;
  final String? notes;

  const AiPlanPreferences({
    this.startDate,
    this.primaryGoal,
    this.sessionsPerWeek,
    this.experience,
    this.location,
    this.notes,
  });

  Map<String, dynamic> toMap() => {
    if (startDate != null) 'start_date': _formatDateOnly(startDate!),
    if (primaryGoal != null && primaryGoal!.isNotEmpty) 'goal': primaryGoal,
    if (sessionsPerWeek != null) 'sessions_per_week': sessionsPerWeek,
    if (experience != null && experience!.isNotEmpty) 'experience': experience,
    if (location != null && location!.isNotEmpty) 'location': location,
    if (notes != null && notes!.isNotEmpty) 'notes': notes,
  };
}

// ---------------------------------------------------------------------------
// Private parsing helpers (file-private)
// ---------------------------------------------------------------------------

Map<String, dynamic> _unwrapData(Map<String, dynamic> raw) {
  final data = raw['data'];
  return data is Map<String, dynamic> ? data : raw;
}

int? _parseInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is double) return value.round();
  return int.tryParse(value.toString());
}

double? _parseDouble(dynamic value) {
  if (value == null) return null;
  if (value is double) return value;
  if (value is int) return value.toDouble();
  return double.tryParse(value.toString());
}

/// Parses a `yyyy-MM-dd` date string into [DateTime] (UTC midnight).
DateTime? _parseDate(dynamic value) {
  if (value == null) return null;
  final str = value.toString().trim();
  if (str.isEmpty) return null;
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(str);
  if (match != null) {
    final year = int.tryParse(match.group(1)!);
    final month = int.tryParse(match.group(2)!);
    final day = int.tryParse(match.group(3)!);
    if (year != null && month != null && day != null) {
      return DateTime(year, month, day);
    }
  }
  return DateTime.tryParse(str);
}

/// Parses an RFC-3339 / ISO-8601 timestamp string.
DateTime? _parseDateTime(dynamic value) {
  if (value == null) return null;
  final str = value.toString().trim();
  if (str.isEmpty) return null;
  return DateTime.tryParse(str);
}

String _formatDateOnly(DateTime value) {
  final year = value.year.toString().padLeft(4, '0');
  final month = value.month.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}
