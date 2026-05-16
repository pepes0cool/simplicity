import 'package:simplicity_mobile/models/exercise.dart';

class WorkoutSummary {
  final int id;
  final String title;
  final String description;
  final String difficulty;
  final String category;
  final int durationMin;
  final int caloriesBurned;
  final int createdBy;
  final int? createdFor;
  final bool published;
  final String? imageUrl;
  final int likeCount;
  final int dislikeCount;
  final DateTime? createdAt;

  const WorkoutSummary({
    required this.id,
    required this.title,
    required this.description,
    required this.difficulty,
    required this.category,
    required this.durationMin,
    required this.caloriesBurned,
    required this.createdBy,
    required this.createdFor,
    required this.published,
    required this.imageUrl,
    required this.likeCount,
    required this.dislikeCount,
    required this.createdAt,
  });

  factory WorkoutSummary.fromMap(Map<String, dynamic> json) {
    return WorkoutSummary(
      id: _intValue(json['id']),
      title: _stringValue(json['title']),
      description: _stringValue(json['description']),
      difficulty: _stringValue(json['difficulty']),
      category: _stringValue(json['category']),
      durationMin: _intValue(json['duration_min']),
      caloriesBurned: _intValue(json['calories_burned']),
      createdBy: _intValue(json['created_by']),
      createdFor: _intOrNull(json['created_for']),
      published: _boolValue(json['published']),
      imageUrl:
          _stringOrNull(json['image_url']) ?? _stringOrNull(json['imageUrl']),
      likeCount: _intValue(json['like_count']),
      dislikeCount: _intValue(json['dislike_count']),
      createdAt: _dateTimeOrNull(json['created_at']),
    );
  }
}

class WorkoutDetail extends WorkoutSummary {
  final int aiPlanLinkCount;
  final List<WorkoutDetailExercise> exercises;

  const WorkoutDetail({
    required super.id,
    required super.title,
    required super.description,
    required super.difficulty,
    required super.category,
    required super.durationMin,
    required super.caloriesBurned,
    required super.createdBy,
    required super.createdFor,
    required super.published,
    required super.imageUrl,
    required super.likeCount,
    required super.dislikeCount,
    required super.createdAt,
    required this.aiPlanLinkCount,
    required this.exercises,
  });

  factory WorkoutDetail.fromMap(Map<String, dynamic> json) {
    return WorkoutDetail(
      id: _intValue(json['id']),
      title: _stringValue(json['title']),
      description: _stringValue(json['description']),
      difficulty: _stringValue(json['difficulty']),
      category: _stringValue(json['category']),
      durationMin: _intValue(json['duration_min']),
      caloriesBurned: _intValue(json['calories_burned']),
      createdBy: _intValue(json['created_by']),
      createdFor: _intOrNull(json['created_for']),
      published: _boolValue(json['published']),
      imageUrl:
          _stringOrNull(json['image_url']) ?? _stringOrNull(json['imageUrl']),
      likeCount: _intValue(json['like_count']),
      dislikeCount: _intValue(json['dislike_count']),
      createdAt: _dateTimeOrNull(json['created_at']),
      aiPlanLinkCount: _intOrNull(json['ai_plan_link_count']) ?? 0,
      exercises: _exerciseList(json['exercises']),
    );
  }
}

class WorkoutDetailExercise {
  final int workoutExerciseId;
  final String exerciseId;
  final String name;
  final String? equipment;
  final int orderNo;
  final int sets;
  final int reps;
  final int minReps;
  final int maxReps;
  final int restSeconds;
  final String? tempo;
  final bool unilateral;
  final String? firstImageUrl;

  const WorkoutDetailExercise({
    required this.workoutExerciseId,
    required this.exerciseId,
    required this.name,
    required this.equipment,
    required this.orderNo,
    required this.sets,
    required this.reps,
    required this.minReps,
    required this.maxReps,
    required this.restSeconds,
    required this.tempo,
    required this.unilateral,
    required this.firstImageUrl,
  });

  factory WorkoutDetailExercise.fromMap(Map<String, dynamic> json) {
    return WorkoutDetailExercise(
      workoutExerciseId: _intValue(json['workout_exercise_id']),
      exerciseId: _stringValue(json['exercise_id']),
      name: _stringValue(json['name']),
      equipment: _stringOrNull(json['equipment']),
      orderNo: _intValue(json['order_no']),
      sets: _intValue(json['sets']),
      reps: _intValue(json['reps']),
      minReps: _intValue(json['min_reps']),
      maxReps: _intValue(json['max_reps']),
      restSeconds: _intValue(json['rest_seconds']),
      tempo: _stringOrNull(json['tempo']),
      unilateral: _boolValue(json['unilateral']),
      firstImageUrl:
          _stringOrNull(json['first_image_url']) ??
          _stringOrNull(json['firstImageUrl']),
    );
  }

  ExerciseSummary toExerciseSummary({
    String? workoutDifficulty,
    String? workoutCategory,
  }) {
    return ExerciseSummary(
      id: exerciseId,
      name: name,
      level: _prettyLabel(workoutDifficulty),
      category: _prettyLabel(workoutCategory),
      equipment: equipment,
      imageUrl: firstImageUrl,
    );
  }

  String get setAndRepLabel {
    final hasRange = minReps > 0 && maxReps > 0 && minReps != maxReps;
    final repLabel = hasRange ? '$minReps-$maxReps reps' : '$reps reps';
    return '$sets sets • $repLabel';
  }
}

List<WorkoutDetailExercise> _exerciseList(dynamic value) {
  if (value is! List) return const [];
  return value
      .whereType<Map<String, dynamic>>()
      .map(WorkoutDetailExercise.fromMap)
      .toList();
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

bool _boolValue(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  return value?.toString().toLowerCase() == 'true';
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

String? _prettyLabel(String? raw) {
  final text = _stringOrNull(raw);
  if (text == null) return null;
  return text
      .split('_')
      .where((part) => part.isNotEmpty)
      .map(
        (part) => '${part[0].toUpperCase()}${part.substring(1).toLowerCase()}',
      )
      .join(' ');
}
