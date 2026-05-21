import 'dart:math' as math;

import 'package:simplicity_mobile/models/ai_backend_plan.dart';
import 'package:simplicity_mobile/models/exercise.dart';
import 'package:simplicity_mobile/models/nutrition.dart';
import 'package:simplicity_mobile/widgets/workout/workout_builder.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_service.dart';

class AiMealPlanSeed {
  final String title;
  final String description;
  final List<AiMealPlanSeedItem> items;

  const AiMealPlanSeed({
    required this.title,
    required this.description,
    required this.items,
  });
}

class AiMealPlanSeedItem {
  final FoodSearchItem food;
  final int dayNumber;
  final String mealTime;
  final double quantityMultiplier;

  const AiMealPlanSeedItem({
    required this.food,
    required this.dayNumber,
    required this.mealTime,
    required this.quantityMultiplier,
  });
}

class AiPlanSyncService {
  static const _exercisePrefKey = 'ai.exercise.preferences.v1';
  static const _foodPrefKey = 'ai.food.preferences.v1';
  static WorkoutDraft? _pendingWorkoutDraft;

  static WorkoutDraft? takePendingWorkoutDraft() {
    final draft = _pendingWorkoutDraft;
    _pendingWorkoutDraft = null;
    return draft;
  }

  static Future<void> seedWorkoutBuilder(AiPlanDay day) async {
    _pendingWorkoutDraft = await buildWorkoutDraftForDay(day);
  }

  static Future<WorkoutDraft> buildWorkoutDraftForDay(AiPlanDay day) async {
    final selected = <WorkoutExerciseInput>[];
    final seenIds = <String>{};

    for (final workout in day.workouts) {
      if (workout.workoutId <= 0) continue;
      try {
        final detail = await ApiService.getWorkoutDetail(workout.workoutId);
        for (final exercise in detail.exercises) {
          if (!seenIds.add(exercise.exerciseId)) continue;
          selected.add(
            WorkoutExerciseInput(
              exercise: exercise.toExerciseSummary(
                workoutDifficulty: detail.difficulty,
                workoutCategory: detail.category,
              ),
              sets: math.max(exercise.sets, 1),
              reps: math.max(
                exercise.reps > 0 ? exercise.reps : exercise.maxReps,
                1,
              ),
            ),
          );
        }
      } catch (_) {}
    }

    if (selected.isEmpty) {
      for (final workout in day.workouts) {
        final query = [
          workout.title,
          workout.category,
          day.focus,
        ].where((part) => part.trim().isNotEmpty).join(' ');
        final results = await _safeSearchExercises(query);
        for (final exercise in results) {
          if (!seenIds.add(exercise.id)) continue;
          selected.add(WorkoutExerciseInput(exercise: exercise));
          if (selected.length >= 8) break;
        }
        if (selected.length >= 8) break;
      }
    }

    if (selected.isEmpty) {
      throw const AiPlanSyncException(
        'No matching exercises were found for this AI workout day.',
      );
    }

    final titleBase = day.focus.trim().isEmpty
        ? 'AI Workout'
        : day.focus.trim();
    return WorkoutDraft(
      title: '$titleBase • Day ${day.dayNumber}',
      exercises: selected,
    );
  }

  static Future<AiMealPlanSeed> buildMealPlanSeedForDay(AiPlanDay day) async {
    final items = <AiMealPlanSeedItem>[];
    final usedFoodIds = <int>{};
    for (int mealIndex = 0; mealIndex < day.meals.length; mealIndex++) {
      final meal = day.meals[mealIndex];
      final query = (meal.foodName ?? '').trim().isNotEmpty
          ? meal.foodName!.trim()
          : '${day.focus} ${meal.mealTime}';
      final foods = await _safeSearchFoods(query);
      if (foods.isEmpty) continue;
      final selectedFood = _selectFoodForMeal(
        foods: foods,
        dayNumber: day.dayNumber,
        mealIndex: mealIndex,
        usedFoodIds: usedFoodIds,
      );
      usedFoodIds.add(selectedFood.id);
      items.add(
        AiMealPlanSeedItem(
          food: selectedFood,
          dayNumber: day.dayNumber,
          mealTime: meal.mealTime.toUpperCase(),
          quantityMultiplier: _estimateQuantityMultiplier(meal, selectedFood),
        ),
      );
    }

    if (items.isEmpty) {
      throw const AiPlanSyncException(
        'No matching foods were found for this AI meal plan day.',
      );
    }

    final titleBase = day.focus.trim().isEmpty
        ? 'AI Meal Plan'
        : day.focus.trim();
    return AiMealPlanSeed(
      title: '$titleBase • Day ${day.dayNumber}',
      description:
          'Seeded from your AI Coach day so you can fine-tune foods and portions.',
      items: items,
    );
  }

  static Future<CreateNutritionMealPlanRequest> buildLinkedMealPlanRequest({
    required int aiPlanId,
    required AiPlanDay day,
    String? title,
    String? description,
  }) async {
    final seed = await buildMealPlanSeedForDay(day);
    return CreateNutritionMealPlanRequest(
      title: title ?? seed.title,
      description: description ?? seed.description,
      dietTags: const ['NONE'],
      sourceAiPlanId: aiPlanId,
      sourceAiPlanDayNumber: day.dayNumber,
      items: [
        for (int index = 0; index < seed.items.length; index++)
          CreateNutritionMealPlanItemRequest(
            foodId: seed.items[index].food.id,
            dayNumber: seed.items[index].dayNumber,
            mealTime: seed.items[index].mealTime,
            quantityMultiplier: seed.items[index].quantityMultiplier,
            orderNo: index + 1,
          ),
      ],
    );
  }

  static Future<NutritionMealPlan> createLinkedMealPlanForDay({
    required int aiPlanId,
    required AiPlanDay day,
    String? title,
    String? description,
  }) async {
    final request = await buildLinkedMealPlanRequest(
      aiPlanId: aiPlanId,
      day: day,
      title: title,
      description: description,
    );
    return ApiService.createMealPlan(request);
  }

  static Future<List<ExerciseSummary>> suggestReplacementExercises({
    required AiPlanDay day,
    required AiPlanWorkout currentWorkout,
  }) async {
    final query = [
      currentWorkout.title,
      currentWorkout.category,
      day.focus,
    ].where((part) => part.trim().isNotEmpty).join(' ');
    final candidates = await _safeSearchExercises(query);
    final prefs = await _loadPreferenceMap(_exercisePrefKey);
    final scored =
        candidates
            .where((item) => item.id != '${currentWorkout.workoutId}')
            .toList()
          ..sort(
            (left, right) =>
                _scoreExercise(
                  day: day,
                  currentWorkout: currentWorkout,
                  candidate: right,
                  prefs: prefs,
                ).compareTo(
                  _scoreExercise(
                    day: day,
                    currentWorkout: currentWorkout,
                    candidate: left,
                    prefs: prefs,
                  ),
                ),
          );
    return scored.take(8).toList(growable: false);
  }

  static Future<List<FoodSearchItem>> suggestReplacementFoods({
    required AiPlanDay day,
    required AiPlanMeal currentMeal,
  }) async {
    final query = [
      currentMeal.foodName ?? '',
      currentMeal.mealTime,
      day.focus,
    ].where((part) => part.trim().isNotEmpty).join(' ');
    final candidates = await _safeSearchFoods(query);
    final prefs = await _loadPreferenceMap(_foodPrefKey);
    final scored =
        candidates.where((item) => item.id != currentMeal.foodId).toList()
          ..sort(
            (left, right) =>
                _scoreFood(
                  meal: currentMeal,
                  candidate: right,
                  prefs: prefs,
                ).compareTo(
                  _scoreFood(meal: currentMeal, candidate: left, prefs: prefs),
                ),
          );
    return scored.take(8).toList(growable: false);
  }

  static Future<void> recordExercisePreference(ExerciseSummary exercise) async {
    await _bumpPreference(_exercisePrefKey, exercise.id);
    await _bumpPreference(
      _exercisePrefKey,
      'name:${exercise.name.toLowerCase()}',
    );
    if ((exercise.category ?? '').trim().isNotEmpty) {
      await _bumpPreference(
        _exercisePrefKey,
        'category:${exercise.category!.toLowerCase()}',
      );
    }
    if ((exercise.equipment ?? '').trim().isNotEmpty) {
      await _bumpPreference(
        _exercisePrefKey,
        'equipment:${exercise.equipment!.toLowerCase()}',
      );
    }
  }

  static Future<void> recordFoodPreference(FoodSearchItem food) async {
    await _bumpPreference(_foodPrefKey, '${food.id}');
    await _bumpPreference(_foodPrefKey, 'name:${food.name.toLowerCase()}');
    if ((food.category ?? '').trim().isNotEmpty) {
      await _bumpPreference(
        _foodPrefKey,
        'category:${food.category!.toLowerCase()}',
      );
    }
  }

  static Future<List<ExerciseSummary>> _safeSearchExercises(
    String query,
  ) async {
    final normalized = query.trim();
    if (normalized.isEmpty) return const [];
    try {
      return await ApiService.searchExercises(
        category: '',
        query: normalized,
        limit: 24,
      );
    } catch (_) {
      return const [];
    }
  }

  static Future<List<FoodSearchItem>> _safeSearchFoods(String query) async {
    final normalized = query.trim();
    if (normalized.isEmpty) return const [];
    try {
      return await ApiService.searchFoods(query: normalized, limit: 24);
    } catch (_) {
      return const [];
    }
  }

  static FoodSearchItem _selectFoodForMeal({
    required List<FoodSearchItem> foods,
    required int dayNumber,
    required int mealIndex,
    required Set<int> usedFoodIds,
  }) {
    final startIndex = ((dayNumber - 1) * 4 + mealIndex).abs() % foods.length;
    for (int offset = 0; offset < foods.length; offset++) {
      final candidate = foods[(startIndex + offset) % foods.length];
      if (!usedFoodIds.contains(candidate.id)) return candidate;
    }
    return foods[startIndex];
  }

  static double _estimateQuantityMultiplier(
    AiPlanMeal meal,
    FoodSearchItem food,
  ) {
    final baseCalories = food.calories ?? 0;
    if (baseCalories <= 0 || meal.targetCalories <= 0) return 1.0;
    return (meal.targetCalories / baseCalories).clamp(0.5, 2.5);
  }

  static Future<Map<String, int>> _loadPreferenceMap(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final values = prefs.getStringList(key) ?? const [];
    final map = <String, int>{};
    for (final entry in values) {
      final parts = entry.split('=');
      if (parts.length != 2) continue;
      final count = int.tryParse(parts[1]) ?? 0;
      if (count > 0) map[parts[0]] = count;
    }
    return map;
  }

  static Future<void> _bumpPreference(String key, String rawToken) async {
    final token = rawToken.trim();
    if (token.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final map = await _loadPreferenceMap(key);
    map[token] = (map[token] ?? 0) + 1;
    await prefs.setStringList(
      key,
      map.entries.map((entry) => '${entry.key}=${entry.value}').toList(),
    );
  }

  static int _scoreExercise({
    required AiPlanDay day,
    required AiPlanWorkout currentWorkout,
    required ExerciseSummary candidate,
    required Map<String, int> prefs,
  }) {
    var score = 0;
    score += prefs[candidate.id] ?? 0;
    score += prefs['name:${candidate.name.toLowerCase()}'] ?? 0;
    if ((candidate.category ?? '').trim().isNotEmpty) {
      score +=
          (prefs['category:${candidate.category!.toLowerCase()}'] ?? 0) * 3;
      if (candidate.category!.toLowerCase().contains(
        currentWorkout.category.toLowerCase(),
      )) {
        score += 4;
      }
      if (day.focus.toLowerCase().contains(candidate.category!.toLowerCase())) {
        score += 3;
      }
    }
    if ((candidate.equipment ?? '').trim().isNotEmpty) {
      score +=
          (prefs['equipment:${candidate.equipment!.toLowerCase()}'] ?? 0) * 2;
    }
    final titleTokens = currentWorkout.title.toLowerCase().split(
      RegExp(r'[\s/&,_-]+'),
    );
    for (final token in titleTokens) {
      if (token.length < 3) continue;
      if (candidate.name.toLowerCase().contains(token)) score += 2;
    }
    return score;
  }

  static int _scoreFood({
    required AiPlanMeal meal,
    required FoodSearchItem candidate,
    required Map<String, int> prefs,
  }) {
    var score = 0;
    score += prefs['${candidate.id}'] ?? 0;
    score += prefs['name:${candidate.name.toLowerCase()}'] ?? 0;
    if ((candidate.category ?? '').trim().isNotEmpty) {
      score +=
          (prefs['category:${candidate.category!.toLowerCase()}'] ?? 0) * 3;
    }
    final calorieDelta =
        ((candidate.calories ?? meal.targetCalories) - meal.targetCalories)
            .abs();
    score -= (calorieDelta / 40).round();
    final proteinDelta =
        ((candidate.proteinG ?? meal.targetProteinG) - meal.targetProteinG)
            .abs();
    score -= proteinDelta.round();
    final nameTokens = (meal.foodName ?? meal.mealTime).toLowerCase().split(
      RegExp(r'[\s/&,_-]+'),
    );
    for (final token in nameTokens) {
      if (token.length < 3) continue;
      if (candidate.name.toLowerCase().contains(token)) score += 2;
    }
    return score;
  }
}

class AiPlanSyncException implements Exception {
  final String message;

  const AiPlanSyncException(this.message);

  @override
  String toString() => message;
}
