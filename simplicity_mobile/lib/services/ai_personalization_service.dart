import 'dart:async';

import '../models/ai_backend_plan.dart';
import '../models/ai_plan.dart';
import '../models/nutrition.dart';
import '../models/signup_data.dart';
import 'api_service.dart';

class AiPersonalizationService {
  static AiProfile? _profile;
  static AiPlan? _plan;
  static List<MealPlanDay>? _mealPlan;

  /// Hydrate profile from signup data if available.
  static void hydrateFromSignup(SignupData signup) {
    if (signup.heightCm == null || signup.weightKg == null) return;
    _profile = AiProfile(
      heightCm: signup.heightCm!,
      weightKg: signup.weightKg!,
      goal: signup.goals.isNotEmpty ? signup.goals.first : 'General fitness',
      activityLevel: signup.activeType ?? 'Moderately active',
      // Keep training preferences separate from device/GPS location used by Nearby.
      trainingLocation: 'Gym',
      experience: 'Beginner',
      sessionsPerWeek: 4,
    );
  }

  static Future<void> saveProfile(AiProfile profile) async {
    // Simulate latency and local persistence.
    await Future.delayed(const Duration(milliseconds: 400));
    _profile = profile;
  }

  static Future<AiPlan> generatePlan({
    Duration delay = const Duration(seconds: 2),
  }) async {
    final profile =
        _profile ??
        const AiProfile(
          heightCm: 172,
          weightKg: 68,
          goal: 'General fitness',
          activityLevel: 'Moderately active',
          trainingLocation: 'Home',
          experience: 'Beginner',
          sessionsPerWeek: 4,
        );
    await Future.delayed(delay);
    _plan = AiPlanFactory.buildFromProfile(profile);
    return _plan!;
  }

  static Future<List<MealPlanDay>> seedMeals() async {
    try {
      final mealPlans = await ApiService.listMealPlans(pageSize: 5);
      if (mealPlans.isNotEmpty) {
        final detail = await ApiService.getMealPlanDetail(mealPlans.first.id);
        cacheMealPlan(detail);
        if (_mealPlan != null && _mealPlan!.isNotEmpty) {
          return _mealPlan!;
        }
      }
    } catch (_) {
      // Fall back to the local mock when the backend meal-plan flow is unavailable.
    }

    await Future.delayed(const Duration(milliseconds: 450));
    _mealPlan = AiPlanFactory.buildMealPlan();
    return _mealPlan!;
  }

  static AiPlan? get cachedPlan => _plan;
  static List<MealPlanDay>? get cachedMeals => _mealPlan;
  static AiProfile? get cachedProfile => _profile;

  static Future<AiPlan> regeneratePlan() {
    return generatePlan(delay: const Duration(seconds: 2));
  }

  static Future<AiBackendPlan?> ensureBackendPlan() async {
    try {
      final existing = await ApiService.getCurrentAiPlan(forceRefresh: true);
      if (existing != null) {
        return existing;
      }
    } catch (_) {
      // Fall through and try generating a fresh plan.
    }

    try {
      return await ApiService.generateAiPlan();
    } catch (_) {
      return null;
    }
  }

  static void cacheMealPlan(NutritionMealPlan plan) {
    final itemsByDay = <int, List<NutritionMealPlanItem>>{};
    for (final item in plan.items) {
      itemsByDay.putIfAbsent(item.dayNumber, () => []).add(item);
    }

    final sortedDays = itemsByDay.keys.toList()..sort();
    _mealPlan = sortedDays.map((dayNumber) {
      final items = itemsByDay[dayNumber]!
        ..sort((left, right) {
          final mealCompare = left.mealTime.compareTo(right.mealTime);
          if (mealCompare != 0) return mealCompare;
          return left.orderNo.compareTo(right.orderNo);
        });

      return MealPlanDay(
        title: sortedDays.length == 1 ? plan.title : 'Day $dayNumber',
        totalKcal: items.fold<int>(
          0,
          (sum, item) => sum + item.plannedCalories.round(),
        ),
        meals: items
            .map(
              (item) => MealItem(
                name: item.foodName ?? 'Planned meal',
                calories: '${item.plannedCalories.round()}kcal',
                protein: '${item.plannedProtein.round()}g',
                carbs: '${item.plannedCarbs.round()}g',
                fat: '${item.plannedFat.round()}g',
                image: item.foodImageUrl ?? '',
              ),
            )
            .toList(),
      );
    }).toList();
  }

  static void clearCache() {
    _profile = null;
    _plan = null;
    _mealPlan = null;
  }
}
