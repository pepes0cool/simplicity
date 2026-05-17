class StartWorkoutSessionResult {
  final bool started;
  final int? sessionId;
  final int? activeSessionId;
  final String? message;

  const StartWorkoutSessionResult({
    required this.started,
    this.sessionId,
    this.activeSessionId,
    this.message,
  });
}

class WorkoutActiveSession {
  final bool hasActiveSession;
  final WorkoutActiveSessionInfo? session;
  final bool isFinished;
  final WorkoutSessionNextStep? nextStep;

  const WorkoutActiveSession({
    required this.hasActiveSession,
    this.session,
    this.isFinished = false,
    this.nextStep,
  });

  factory WorkoutActiveSession.fromMap(Map<String, dynamic> json) {
    return WorkoutActiveSession(
      hasActiveSession: _boolValue(json['has_active_session']),
      session: json['session'] is Map<String, dynamic>
          ? WorkoutActiveSessionInfo.fromMap(
              json['session'] as Map<String, dynamic>,
            )
          : null,
      isFinished: _boolValue(json['is_finished']),
      nextStep: json['next_step'] is Map<String, dynamic>
          ? WorkoutSessionNextStep.fromMap(
              json['next_step'] as Map<String, dynamic>,
            )
          : null,
    );
  }
}

class WorkoutActiveSessionInfo {
  final int sessionId;
  final int? workoutId;
  final String workoutTitle;
  final DateTime? startTime;

  const WorkoutActiveSessionInfo({
    required this.sessionId,
    required this.workoutId,
    required this.workoutTitle,
    required this.startTime,
  });

  factory WorkoutActiveSessionInfo.fromMap(Map<String, dynamic> json) {
    return WorkoutActiveSessionInfo(
      sessionId: _intValue(json['session_id']),
      workoutId: _intOrNull(json['workout_id']),
      workoutTitle: _stringValue(json['workout_title']),
      startTime: _dateTimeOrNull(json['start_time']),
    );
  }
}

class WorkoutSessionNextStep {
  final int blueprintId;
  final String exerciseName;
  final int minReps;
  final int maxReps;
  final int restSeconds;
  final String? tempo;
  final int orderNo;
  final int targetSets;
  final int completedSets;

  const WorkoutSessionNextStep({
    required this.blueprintId,
    required this.exerciseName,
    required this.minReps,
    required this.maxReps,
    required this.restSeconds,
    required this.tempo,
    required this.orderNo,
    required this.targetSets,
    required this.completedSets,
  });

  factory WorkoutSessionNextStep.fromMap(Map<String, dynamic> json) {
    return WorkoutSessionNextStep(
      blueprintId: _intValue(json['blueprint_id']),
      exerciseName: _stringValue(json['exercise_name']),
      minReps: _intValue(json['min_reps']),
      maxReps: _intValue(json['max_reps']),
      restSeconds: _intValue(json['rest_seconds']),
      tempo: _stringOrNull(json['tempo']),
      orderNo: _intValue(json['order_no']),
      targetSets: _intValue(json['target_sets']),
      completedSets: _intValue(json['completed_sets']),
    );
  }

  int get nextSetNumber => completedSets + 1;
}

class LogWorkoutSetResult {
  final bool isFinished;
  final String? message;
  final WorkoutSessionNextStep? nextStep;

  const LogWorkoutSetResult({
    required this.isFinished,
    this.message,
    this.nextStep,
  });

  factory LogWorkoutSetResult.fromMap(Map<String, dynamic> json) {
    return LogWorkoutSetResult(
      isFinished: _boolValue(json['is_finished']),
      message: _stringOrNull(json['message']),
      nextStep: json['next_step'] is Map<String, dynamic>
          ? WorkoutSessionNextStep.fromMap(
              json['next_step'] as Map<String, dynamic>,
            )
          : null,
    );
  }
}

class WorkoutSessionSummary {
  final int sessionId;
  final String workoutTitle;
  final DateTime? startTime;
  final DateTime? endTime;
  final int durationMinutes;
  final int durationSeconds;
  final double totalCaloriesBurned;
  final double totalVolumeKg;
  final int totalSetsCompleted;

  const WorkoutSessionSummary({
    required this.sessionId,
    required this.workoutTitle,
    required this.startTime,
    required this.endTime,
    required this.durationMinutes,
    required this.durationSeconds,
    required this.totalCaloriesBurned,
    required this.totalVolumeKg,
    required this.totalSetsCompleted,
  });

  factory WorkoutSessionSummary.fromMap(Map<String, dynamic> json) {
    return WorkoutSessionSummary(
      sessionId: _intValue(json['session_id']),
      workoutTitle: _stringValue(json['workout_title']),
      startTime: _dateTimeOrNull(json['start_time']),
      endTime: _dateTimeOrNull(json['end_time']),
      durationMinutes: _intValue(json['duration_minutes']),
      durationSeconds: _intValue(json['duration_seconds']),
      totalCaloriesBurned: _doubleValue(json['total_calories_burned']),
      totalVolumeKg: _doubleValue(json['total_volume_kg']),
      totalSetsCompleted: _intValue(json['total_sets_completed']),
    );
  }
}

class WorkoutHistoryItem {
  final int id;
  final int? workoutId;
  final String title;
  final String? category;
  final DateTime? startTime;
  final DateTime? endTime;
  final double totalCaloriesBurned;
  final String? notes;
  final int exerciseCount;

  const WorkoutHistoryItem({
    required this.id,
    required this.workoutId,
    required this.title,
    required this.category,
    required this.startTime,
    required this.endTime,
    required this.totalCaloriesBurned,
    required this.notes,
    required this.exerciseCount,
  });

  factory WorkoutHistoryItem.fromMap(Map<String, dynamic> json) {
    return WorkoutHistoryItem(
      id: _intValue(json['id']),
      workoutId: _intOrNull(json['workout_id']),
      title: _stringValue(json['title']),
      category: _stringOrNull(json['category']),
      startTime: _dateTimeOrNull(json['start_time']),
      endTime: _dateTimeOrNull(json['end_time']),
      totalCaloriesBurned: _doubleValue(json['total_calories_burned']),
      notes: _stringOrNull(json['notes']),
      exerciseCount: _intValue(json['exercise_count']),
    );
  }
}

class WorkoutHistoryDetail {
  final int id;
  final String title;
  final DateTime? startTime;
  final DateTime? endTime;
  final List<WorkoutHistoryExercise> exercises;

  const WorkoutHistoryDetail({
    required this.id,
    required this.title,
    required this.startTime,
    required this.endTime,
    required this.exercises,
  });

  factory WorkoutHistoryDetail.fromMap(Map<String, dynamic> json) {
    return WorkoutHistoryDetail(
      id: _intValue(json['id']),
      title: _stringValue(json['workout_title_snapshot'] ?? json['title']),
      startTime: _dateTimeOrNull(json['start_time']),
      endTime: _dateTimeOrNull(json['end_time']),
      exercises: _historyExerciseList(json['exercises']),
    );
  }
}

class WorkoutHistoryExercise {
  final String exerciseName;
  final List<WorkoutLoggedSet> sets;

  const WorkoutHistoryExercise({
    required this.exerciseName,
    required this.sets,
  });

  factory WorkoutHistoryExercise.fromMap(Map<String, dynamic> json) {
    return WorkoutHistoryExercise(
      exerciseName: _stringValue(json['exercise_name_snapshot']),
      sets: _loggedSetList(json['sets']),
    );
  }
}

class WorkoutLoggedSet {
  final int setNumber;
  final double weightKg;
  final int repsCompleted;

  const WorkoutLoggedSet({
    required this.setNumber,
    required this.weightKg,
    required this.repsCompleted,
  });

  factory WorkoutLoggedSet.fromMap(Map<String, dynamic> json) {
    return WorkoutLoggedSet(
      setNumber: _intValue(json['set_number']),
      weightKg: _doubleValue(json['weight_kg']),
      repsCompleted: _intValue(json['reps_completed']),
    );
  }
}

List<WorkoutHistoryExercise> _historyExerciseList(dynamic value) {
  if (value is! List) return const [];
  return value
      .whereType<Map<String, dynamic>>()
      .map(WorkoutHistoryExercise.fromMap)
      .toList();
}

List<WorkoutLoggedSet> _loggedSetList(dynamic value) {
  if (value is! List) return const [];
  return value
      .whereType<Map<String, dynamic>>()
      .map(WorkoutLoggedSet.fromMap)
      .toList();
}

bool _boolValue(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  return value?.toString().toLowerCase() == 'true';
}

int _intValue(dynamic value) {
  if (value is int) return value;
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

int? _intOrNull(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  return int.tryParse(value.toString());
}

double _doubleValue(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

DateTime? _dateTimeOrNull(dynamic value) {
  if (value == null) return null;
  if (value is String) return DateTime.tryParse(value);
  return DateTime.tryParse(value.toString());
}

String _stringValue(dynamic value) {
  if (value == null) return '';
  return value.toString();
}

String? _stringOrNull(dynamic value) {
  final text = _stringValue(value).trim();
  return text.isEmpty ? null : text;
}
