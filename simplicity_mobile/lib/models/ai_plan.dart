import 'dart:math';

class AiProfile {
  final double heightCm;
  final double weightKg;
  final String goal;
  final String activityLevel;
  final String trainingLocation;
  final String experience;
  final int sessionsPerWeek;

  const AiProfile({
    required this.heightCm,
    required this.weightKg,
    required this.goal,
    required this.activityLevel,
    required this.trainingLocation,
    required this.experience,
    required this.sessionsPerWeek,
  });
}

class AiTargets {
  final int calories;
  final int protein;
  final int carbs;
  final int fat;

  const AiTargets({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
  });
}

class AiWeeklySession {
  final String title;
  final String focus;
  final String duration;
  final String intensity;

  const AiWeeklySession({
    required this.title,
    required this.focus,
    required this.duration,
    required this.intensity,
  });
}

class AiChartPoint {
  final DateTime day;
  final double value;

  const AiChartPoint({required this.day, required this.value});
}

class AiPlan {
  final List<String> insights;
  final AiTargets targets;
  final List<AiWeeklySession> weeklyPlan;
  final List<AiChartPoint> chart;
  final List<String> recommendedWorkouts;
  final double bmi;
  final List<String> goalTags;

  const AiPlan({
    required this.insights,
    required this.targets,
    required this.weeklyPlan,
    required this.chart,
    required this.recommendedWorkouts,
    required this.bmi,
    required this.goalTags,
  });

  AiPlan copyWith({
    List<String>? insights,
    AiTargets? targets,
    List<AiWeeklySession>? weeklyPlan,
    List<AiChartPoint>? chart,
    List<String>? recommendedWorkouts,
  }) {
    return AiPlan(
      insights: insights ?? this.insights,
      targets: targets ?? this.targets,
      weeklyPlan: weeklyPlan ?? this.weeklyPlan,
      chart: chart ?? this.chart,
      recommendedWorkouts: recommendedWorkouts ?? this.recommendedWorkouts,
      bmi: bmi,
      goalTags: goalTags,
    );
  }
}

class MealPlanDay {
  final String title;
  final int totalKcal;
  final List<MealItem> meals;

  const MealPlanDay({
    required this.title,
    required this.totalKcal,
    required this.meals,
  });
}

class MealItem {
  final String name;
  final String calories;
  final String protein;
  final String carbs;
  final String fat;
  final String image;

  const MealItem({
    required this.name,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.image,
  });
}

class AiPlanFactory {
  static AiPlan buildFromProfile(AiProfile profile, {int? seed}) {
    final rnd = Random(seed ?? DateTime.now().millisecondsSinceEpoch);
    final baseCalories = _goalCalories(profile.goal, profile.activityLevel);
    final protein = (profile.weightKg * 2.0).round();
    final carbs = (baseCalories * 0.4 / 4).round();
    final fat = (baseCalories * 0.25 / 9).round();
    final bmi = profile.weightKg / ((profile.heightCm / 100) * (profile.heightCm / 100));
    final bmiCategory = _bmiCategory(bmi);
    final tags = <String>{
      profile.goal.toLowerCase(),
      profile.activityLevel.toLowerCase(),
      profile.trainingLocation.toLowerCase(),
      profile.experience.toLowerCase(),
      bmiCategory.toLowerCase(),
      _intensityForFreq(profile.sessionsPerWeek).toLowerCase(),
    };
    final chart = List.generate(
      10,
      (i) => AiChartPoint(
        day: DateTime.now().subtract(Duration(days: 9 - i)),
        value: baseCalories * (0.95 + rnd.nextDouble() * 0.1),
      ),
    );
    final weeklyPlan = List.generate(profile.sessionsPerWeek, (i) {
      final focus = ['Strength', 'Conditioning', 'Mobility', 'Core'][i % 4];
      final intensity = ['Easy', 'Moderate', 'Hard'][rnd.nextInt(3)];
      return AiWeeklySession(
        title: 'Session ${i + 1}',
        focus: '$focus + ${profile.trainingLocation}',
        duration: '${45 + rnd.nextInt(16)} mins',
        intensity: intensity,
      );
    });

    final insights = [
      'Push $protein g protein/day to support ${profile.goal.toLowerCase()}.',
      'Keep sessions short (${weeklyPlan.first.duration}) to match your ${profile.experience.toLowerCase()} level.',
      'Use ${profile.trainingLocation.toLowerCase()} gear for explosiveness on power days.',
      'Stay within ${baseCalories - 150}–${baseCalories + 100} kcal depending on recovery.',
      '${profile.sessionsPerWeek}x/week cadence keeps fatigue balanced with your ${profile.activityLevel.toLowerCase()} routine.',
      'BMI ${bmi.toStringAsFixed(1)} → ${_bmiCategory(bmi)} focus with ${_intensityForFreq(profile.sessionsPerWeek)} split.',
    ];

    final recommendedWorkouts = [
      '${_intensityForFreq(profile.sessionsPerWeek)} split (${profile.sessionsPerWeek}x/week)',
      '$bmiCategory stability block',
      'Mobility reset',
      'Low-impact conditioning',
      'Core stability',
      '${bmiCategory} finisher',
    ];

    return AiPlan(
      insights: insights,
      targets: AiTargets(
        calories: baseCalories,
        protein: protein,
        carbs: carbs,
        fat: fat,
      ),
      weeklyPlan: weeklyPlan,
      chart: chart,
      recommendedWorkouts: recommendedWorkouts,
      bmi: bmi,
      goalTags: tags.toList(),
    );
  }

  static List<MealPlanDay> buildMealPlan({int? seed}) {
    final rnd = Random(seed ?? DateTime.now().millisecondsSinceEpoch ~/ 60000);
    const options = [
      MealItem(
        name: 'Avocado Egg Toast',
        calories: '320kcal',
        protein: '42g',
        carbs: '24g',
        fat: '9g',
        image: 'assets/images/meal/avocado_egg_toast.png',
      ),
      MealItem(
        name: 'Banana Smoothie',
        calories: '210kcal',
        protein: '26g',
        carbs: '18g',
        fat: '4g',
        image: 'assets/images/meal/banana_smoothie.png',
      ),
      MealItem(
        name: 'Grill Chicken Salad',
        calories: '560kcal',
        protein: '62g',
        carbs: '44g',
        fat: '14g',
        image: 'assets/images/meal/grill_chicken_salad.png',
      ),
      MealItem(
        name: 'Greek Yogurt Cup',
        calories: '180kcal',
        protein: '22g',
        carbs: '14g',
        fat: '4g',
        image: 'assets/images/meal/greek_yogurt_cup.png',
      ),
      MealItem(
        name: 'Garlic Shrimp Rice',
        calories: '560kcal',
        protein: '62g',
        carbs: '44g',
        fat: '14g',
        image: 'assets/images/meal/garlic_shrimp_rice.png',
      ),
      MealItem(
        name: 'Protein Oat Bowl',
        calories: '420kcal',
        protein: '35g',
        carbs: '48g',
        fat: '9g',
        image: 'assets/images/meal/protein_oat_bowl.png',
      ),
    ];

    MealItem pick() => options[rnd.nextInt(options.length)];

    return [
      MealPlanDay(
        title: 'Breakfast',
        totalKcal: 520,
        meals: [pick(), pick()],
      ),
      MealPlanDay(
        title: 'Lunch',
        totalKcal: 620,
        meals: [pick()],
      ),
      MealPlanDay(
        title: 'Snack',
        totalKcal: 220,
        meals: [pick()],
      ),
      MealPlanDay(
        title: 'Dinner',
        totalKcal: 640,
        meals: [pick()],
      ),
    ];
  }

  static int _goalCalories(String goal, String activity) {
    int base = 2200;
    if (goal.toLowerCase().contains('loss')) base -= 300;
    if (goal.toLowerCase().contains('gain')) base += 250;
    if (activity.toLowerCase().contains('very')) base += 200;
    if (activity.toLowerCase().contains('light')) base -= 100;
    return base;
  }

  static String _bmiCategory(double bmi) {
    if (bmi < 18.5) return 'Lean mass builder';
    if (bmi < 25) return 'Performance balance';
    if (bmi < 30) return 'Recomp';
    return 'Metabolic support';
  }

  static String _intensityForFreq(int sessions) {
    if (sessions <= 3) return 'Full-body';
    if (sessions == 4) return 'Upper/Lower';
    if (sessions == 5) return 'Push/Pull/Legs';
    return 'Hybrid';
  }
}
