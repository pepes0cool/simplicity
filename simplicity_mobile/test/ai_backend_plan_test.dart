import 'package:flutter_test/flutter_test.dart';
import 'package:simplicity_mobile/models/ai_backend_plan.dart';

/// Minimal JSON fixture that matches the backend contract.
final _fullPlanJson = <String, dynamic>{
  'id': 2,
  'user_id': 1,
  'title': '7-Day Weight Loss Plan',
  'summary':
      '3 workout sessions across 7 days with 2003 kcal, 151g protein, '
      '215g carbs, and 60g fat targets per day.',
  'status': 'ACTIVE',
  'source': 'RULE_BASED',
  'is_current': true,
  'primary_goal': 'WEIGHT_LOSS',
  'sessions_per_week': 3,
  'start_date': '2026-05-06',
  'end_date': '2026-05-12',
  'daily_targets': {
    'calories': 2003,
    'protein_g': 150.6,
    'carbs_g': 214.9,
    'fat_g': 60.1,
  },
  'days': [
    {
      'id': 8,
      'day_number': 1,
      'date': '2026-05-06',
      'day_type': 'WORKOUT',
      'focus': 'Strength session',
      'notes': 'Custom workout for weight loss.',
      'targets': {
        'calories': 2003,
        'protein_g': 150.6,
        'carbs_g': 214.9,
        'fat_g': 60.1,
      },
      'workouts': [
        {
          'id': 4,
          'workout_id': 1,
          'title': 'Custom workout',
          'category': 'STRENGTH',
          'difficulty': 'BEGINNER',
          'duration_min': 40,
          'calories_burned': 300,
        },
      ],
      'meals': [
        {
          'id': 29,
          'meal_time': 'BREAKFAST',
          'order_no': 1,
          'target_calories': 501,
          'target_protein_g': 37.7,
          'target_carbs_g': 53.7,
          'target_fat_g': 15.0,
        },
      ],
    },
    {
      'id': 9,
      'day_number': 2,
      'date': '2026-05-07',
      'day_type': 'RECOVERY',
      'focus': 'Recovery and consistency',
      'notes': 'Active recovery day.',
      'targets': {
        'calories': 2003,
        'protein_g': 150.6,
        'carbs_g': 214.9,
        'fat_g': 60.1,
      },
      'workouts': [],
      'meals': [],
    },
  ],
  'created_at': '2026-05-06T12:04:30.84858Z',
  'updated_at': '2026-05-06T12:04:30.84858Z',
};

void main() {
  // ---------------------------------------------------------------------------
  // AiBackendPlan parsing
  // ---------------------------------------------------------------------------
  group('AiBackendPlan.fromMap', () {
    test('parses all top-level fields from direct payload', () {
      final plan = AiBackendPlan.fromMap(_fullPlanJson);

      expect(plan.id, 2);
      expect(plan.userId, 1);
      expect(plan.title, '7-Day Weight Loss Plan');
      expect(plan.status, 'ACTIVE');
      expect(plan.source, 'RULE_BASED');
      expect(plan.isCurrent, isTrue);
      expect(plan.primaryGoal, 'WEIGHT_LOSS');
      expect(plan.sessionsPerWeek, 3);
      expect(plan.startDate, DateTime.parse('2026-05-06'));
      expect(plan.endDate, DateTime.parse('2026-05-12'));
    });

    test('parses daily_targets correctly', () {
      final plan = AiBackendPlan.fromMap(_fullPlanJson);

      expect(plan.dailyTargets.calories, 2003);
      expect(plan.dailyTargets.proteinG, closeTo(150.6, 0.01));
      expect(plan.dailyTargets.carbsG, closeTo(214.9, 0.01));
      expect(plan.dailyTargets.fatG, closeTo(60.1, 0.01));
    });

    test('parses 2 days and identifies workout vs recovery', () {
      final plan = AiBackendPlan.fromMap(_fullPlanJson);

      expect(plan.days.length, 2);
      expect(plan.days[0].isWorkoutDay, isTrue);
      expect(plan.days[1].isRecoveryDay, isTrue);
    });

    test('day 1 has 1 workout and 1 meal', () {
      final plan = AiBackendPlan.fromMap(_fullPlanJson);
      final day1 = plan.days[0];

      expect(day1.workouts.length, 1);
      expect(day1.workouts[0].title, 'Custom workout');
      expect(day1.workouts[0].durationMin, 40);
      expect(day1.workouts[0].caloriesBurned, 300);

      expect(day1.meals.length, 1);
      expect(day1.meals[0].mealTime, 'BREAKFAST');
      expect(day1.meals[0].targetCalories, 501);
    });

    test('recovery day has empty workouts list', () {
      final plan = AiBackendPlan.fromMap(_fullPlanJson);
      final day2 = plan.days[1];

      expect(day2.workouts, isEmpty);
    });

    test('unwraps {"data": {...}} envelope transparently', () {
      final wrapped = <String, dynamic>{'data': _fullPlanJson};
      final plan = AiBackendPlan.fromMap(wrapped);

      expect(plan.id, 2);
      expect(plan.days.length, 2);
    });

    test('tolerates missing optional fields without throwing', () {
      final sparse = <String, dynamic>{
        'id': 99,
        'user_id': 5,
        'days': <dynamic>[],
      };
      final plan = AiBackendPlan.fromMap(sparse);

      expect(plan.id, 99);
      expect(plan.title, '');
      expect(plan.status, '');
      expect(plan.days, isEmpty);
      expect(plan.dailyTargets.calories, 0);
    });

    test('handles int and double interchangeably for numeric fields', () {
      final map = Map<String, dynamic>.from(_fullPlanJson);
      // Replace double with int where backend might send either.
      (map['daily_targets'] as Map<String, dynamic>)['protein_g'] = 150;

      final plan = AiBackendPlan.fromMap(map);
      expect(plan.dailyTargets.proteinG, 150.0);
    });
  });

  // ---------------------------------------------------------------------------
  // AiPlanDay helpers
  // ---------------------------------------------------------------------------
  group('AiPlanDay helpers', () {
    AiPlanDay _buildDay(String dayType) => AiPlanDay.fromMap({
      'id': 1,
      'day_number': 1,
      'date': '2026-05-06',
      'day_type': dayType,
      'focus': '',
      'notes': '',
      'targets': {'calories': 0, 'protein_g': 0, 'carbs_g': 0, 'fat_g': 0},
      'workouts': <dynamic>[],
      'meals': <dynamic>[],
    });

    test('isWorkoutDay is true only for WORKOUT', () {
      expect(_buildDay('WORKOUT').isWorkoutDay, isTrue);
      expect(_buildDay('RECOVERY').isWorkoutDay, isFalse);
    });

    test('isRecoveryDay is true only for RECOVERY', () {
      expect(_buildDay('RECOVERY').isRecoveryDay, isTrue);
      expect(_buildDay('REST').isRecoveryDay, isFalse);
    });

    test('isRestDay is true only for REST', () {
      expect(_buildDay('REST').isRestDay, isTrue);
      expect(_buildDay('RECOVERY').isRestDay, isFalse);
    });
  });

  // ---------------------------------------------------------------------------
  // AiPlanPreferences serialisation
  // ---------------------------------------------------------------------------
  group('AiPlanPreferences.toMap', () {
    test('omits null / empty fields', () {
      final prefs = AiPlanPreferences(primaryGoal: '', sessionsPerWeek: null);
      expect(prefs.toMap(), isEmpty);
    });

    test('includes set fields', () {
      final prefs = AiPlanPreferences(
        primaryGoal: 'WEIGHT_LOSS',
        sessionsPerWeek: 4,
        notes: 'Focus on cardio',
      );
      final map = prefs.toMap();
      expect(map['primary_goal'], 'WEIGHT_LOSS');
      expect(map['sessions_per_week'], 4);
      expect(map['notes'], 'Focus on cardio');
    });
  });

  // ---------------------------------------------------------------------------
  // AiPlanDailyTargets round-trip
  // ---------------------------------------------------------------------------
  group('AiPlanDailyTargets round-trip', () {
    test('toMap → fromMap preserves values', () {
      const original = AiPlanDailyTargets(
        calories: 2003,
        proteinG: 150.6,
        carbsG: 214.9,
        fatG: 60.1,
      );
      final restored = AiPlanDailyTargets.fromMap(original.toMap());

      expect(restored.calories, original.calories);
      expect(restored.proteinG, original.proteinG);
      expect(restored.carbsG, original.carbsG);
      expect(restored.fatG, original.fatG);
    });
  });
}
