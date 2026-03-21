class NutritionPhotoAnalysis {
  final NutritionPhotoAI analysis;
  final List<NutritionFoodCandidate> foodCandidates;

  const NutritionPhotoAnalysis({
    required this.analysis,
    required this.foodCandidates,
  });

  factory NutritionPhotoAnalysis.fromMap(Map<String, dynamic> json) {
    return NutritionPhotoAnalysis(
      analysis: NutritionPhotoAI.fromMap(
        _mapValue(json['analysis']),
      ),
      foodCandidates: _mapList(json['food_candidates'])
          .map(NutritionFoodCandidate.fromMap)
          .toList(),
    );
  }
}

class NutritionPhotoAI {
  final String requestId;
  final String modelVersion;
  final int latencyMs;
  final String? dishName;
  final double? caloriesKcal;
  final List<NutritionPrediction> predictions;

  const NutritionPhotoAI({
    required this.requestId,
    required this.modelVersion,
    required this.latencyMs,
    this.dishName,
    this.caloriesKcal,
    required this.predictions,
  });

  factory NutritionPhotoAI.fromMap(Map<String, dynamic> json) {
    return NutritionPhotoAI(
      requestId: _stringValue(json['request_id']),
      modelVersion: _stringValue(json['model_version']),
      latencyMs: _intValue(json['latency_ms']),
      dishName: _stringOrNull(json['dish_name']),
      caloriesKcal: _doubleOrNull(json['calories_kcal']),
      predictions: _mapList(json['predictions'])
          .map(NutritionPrediction.fromMap)
          .toList(),
    );
  }
}

class NutritionPrediction {
  final String label;
  final double score;

  const NutritionPrediction({
    required this.label,
    required this.score,
  });

  factory NutritionPrediction.fromMap(Map<String, dynamic> json) {
    return NutritionPrediction(
      label: _stringValue(json['label']),
      score: _doubleValue(json['score']),
    );
  }
}

class NutritionFoodCandidate {
  final int foodId;
  final String name;
  final String? imageUrl;
  final String? category;
  final String? cookingMethod;
  final List<String> ingredients;
  final List<String> portionDescription;
  final double? calories;
  final double? proteinG;
  final double? carbsG;
  final double? fatG;
  final String matchedLabel;
  final String matchType;
  final double rankScore;
  final double? aiScore;
  final double suggestedPortionMultiplier;
  final double? suggestedLoggedCalories;
  final String portionReason;

  const NutritionFoodCandidate({
    required this.foodId,
    required this.name,
    this.imageUrl,
    this.category,
    this.cookingMethod,
    required this.ingredients,
    required this.portionDescription,
    this.calories,
    this.proteinG,
    this.carbsG,
    this.fatG,
    required this.matchedLabel,
    required this.matchType,
    required this.rankScore,
    this.aiScore,
    required this.suggestedPortionMultiplier,
    this.suggestedLoggedCalories,
    required this.portionReason,
  });

  factory NutritionFoodCandidate.fromMap(Map<String, dynamic> json) {
    return NutritionFoodCandidate(
      foodId: _intValue(json['food_id']),
      name: _stringValue(json['name']),
      imageUrl: _stringOrNull(json['image_url']),
      category: _stringOrNull(json['category']),
      cookingMethod: _stringOrNull(json['cooking_method']),
      ingredients: _stringList(json['ingredients']),
      portionDescription: _stringList(json['portion_description']),
      calories: _doubleOrNull(json['calories']),
      proteinG: _doubleOrNull(json['protein_g']),
      carbsG: _doubleOrNull(json['carbs_g']),
      fatG: _doubleOrNull(json['fat_g']),
      matchedLabel: _stringValue(json['matched_label']),
      matchType: _stringValue(json['match_type']),
      rankScore: _doubleValue(json['rank_score']),
      aiScore: _doubleOrNull(json['ai_score']),
      suggestedPortionMultiplier:
          _doubleValue(json['suggested_portion_multiplier']),
      suggestedLoggedCalories:
          _doubleOrNull(json['suggested_logged_calories']),
      portionReason: _stringValue(json['portion_reason']),
    );
  }
}

class DailyNutritionDiary {
  final String date;
  final DailyNutritionSummary summary;
  final List<NutritionMealGroup> meals;

  const DailyNutritionDiary({
    required this.date,
    required this.summary,
    required this.meals,
  });

  factory DailyNutritionDiary.fromMap(Map<String, dynamic> json) {
    return DailyNutritionDiary(
      date: _stringValue(json['date']),
      summary: DailyNutritionSummary.fromMap(_mapValue(json['summary'])),
      meals: _mapList(json['meals']).map(NutritionMealGroup.fromMap).toList(),
    );
  }
}

class DailyNutritionSummary {
  final double caloriesConsumed;
  final double proteinConsumed;
  final double carbsConsumed;
  final double fatConsumed;
  final double caloriesPlanned;
  final double proteinPlanned;
  final double carbsPlanned;
  final double fatPlanned;

  const DailyNutritionSummary({
    required this.caloriesConsumed,
    required this.proteinConsumed,
    required this.carbsConsumed,
    required this.fatConsumed,
    required this.caloriesPlanned,
    required this.proteinPlanned,
    required this.carbsPlanned,
    required this.fatPlanned,
  });

  factory DailyNutritionSummary.fromMap(Map<String, dynamic> json) {
    return DailyNutritionSummary(
      caloriesConsumed: _doubleValue(json['calories_consumed']),
      proteinConsumed: _doubleValue(json['protein_consumed']),
      carbsConsumed: _doubleValue(json['carbs_consumed']),
      fatConsumed: _doubleValue(json['fat_consumed']),
      caloriesPlanned: _doubleValue(json['calories_planned']),
      proteinPlanned: _doubleValue(json['protein_planned']),
      carbsPlanned: _doubleValue(json['carbs_planned']),
      fatPlanned: _doubleValue(json['fat_planned']),
    );
  }
}

class NutritionMealGroup {
  final String mealTime;
  final List<NutritionLogEntry> items;

  const NutritionMealGroup({
    required this.mealTime,
    required this.items,
  });

  factory NutritionMealGroup.fromMap(Map<String, dynamic> json) {
    return NutritionMealGroup(
      mealTime: _stringValue(json['meal_time']),
      items: _mapList(json['items']).map(NutritionLogEntry.fromMap).toList(),
    );
  }
}

class NutritionLogEntry {
  final int id;
  final int? foodId;
  final int? mealPlanId;
  final String? logDate;
  final String mealTime;
  final String name;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
  final double portionConsumed;
  final String? imageUrl;
  final String status;

  const NutritionLogEntry({
    required this.id,
    this.foodId,
    this.mealPlanId,
    this.logDate,
    required this.mealTime,
    required this.name,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.portionConsumed,
    this.imageUrl,
    required this.status,
  });

  factory NutritionLogEntry.fromMap(Map<String, dynamic> json) {
    return NutritionLogEntry(
      id: _intValue(json['id']),
      foodId: _intOrNull(json['food_id']),
      mealPlanId: _intOrNull(json['meal_plan_id']),
      logDate: _dateStringOrNull(json['log_date']),
      mealTime: _stringValue(json['meal_time']),
      name: _stringOrNull(json['name']) ??
          _stringValue(json['name_snapshot']),
      calories: _doubleOrNull(json['calories']) ??
          _doubleValue(json['calories_logged']),
      protein: _doubleOrNull(json['protein']) ??
          _doubleOrZero(json['protein_logged']),
      carbs: _doubleOrNull(json['carbs']) ??
          _doubleOrZero(json['carbs_logged']),
      fat: _doubleOrNull(json['fat']) ??
          _doubleOrZero(json['fat_logged']),
      portionConsumed: _doubleOrNull(json['portion_consumed']) ?? 1.0,
      imageUrl: _stringOrNull(json['image_url']),
      status: _stringOrNull(json['status']) ?? 'LOGGED',
    );
  }
}

class ManualNutritionLogRequest {
  final int foodId;
  final DateTime logDate;
  final String mealTime;
  final double portionConsumed;

  const ManualNutritionLogRequest({
    required this.foodId,
    required this.logDate,
    required this.mealTime,
    required this.portionConsumed,
  });

  Map<String, dynamic> toMap() {
    return {
      'food_id': foodId,
      'log_date': _formatDate(logDate),
      'meal_time': mealTime,
      'portion_consumed': portionConsumed,
    };
  }
}

String _formatDate(DateTime value) {
  final year = value.year.toString().padLeft(4, '0');
  final month = value.month.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

Map<String, dynamic> _mapValue(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map(
      (key, val) => MapEntry(key.toString(), val),
    );
  }
  return const <String, dynamic>{};
}

List<Map<String, dynamic>> _mapList(dynamic value) {
  if (value is List) {
    return value
        .whereType<Map>()
        .map((item) => item.map(
              (key, val) => MapEntry(key.toString(), val),
            ))
        .toList();
  }
  return const [];
}

String _stringValue(dynamic value) {
  if (value == null) return '';
  return value.toString();
}

String? _stringOrNull(dynamic value) {
  if (value == null) return null;
  final text = value.toString();
  return text.isEmpty ? null : text;
}

List<String> _stringList(dynamic value) {
  if (value is List) {
    return value.map((item) => item.toString()).toList();
  }
  return const [];
}

int _intValue(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

int? _intOrNull(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

double _doubleValue(dynamic value) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

double _doubleOrZero(dynamic value) {
  return _doubleOrNull(value) ?? 0;
}

double? _doubleOrNull(dynamic value) {
  if (value == null) return null;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

String? _dateStringOrNull(dynamic value) {
  if (value == null) return null;
  if (value is String) return value.isEmpty ? null : value;
  return value.toString();
}
