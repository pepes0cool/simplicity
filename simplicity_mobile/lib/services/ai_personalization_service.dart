import 'dart:async';

import '../models/ai_plan.dart';
import '../models/signup_data.dart';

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
      trainingLocation: signup.location?.isNotEmpty == true
          ? signup.location!
          : 'Gym',
      experience: 'Beginner',
      sessionsPerWeek: 4,
    );
  }

  static Future<void> saveProfile(AiProfile profile) async {
    // Simulate latency and local persistence.
    await Future.delayed(const Duration(milliseconds: 400));
    _profile = profile;
  }

  static Future<AiPlan> generatePlan({Duration delay = const Duration(seconds: 2)}) async {
    final profile = _profile ??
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
}
