import 'package:flutter_test/flutter_test.dart';
import 'package:simplicity_mobile/models/nutrition.dart';
import 'package:simplicity_mobile/models/workout.dart';
import 'package:simplicity_mobile/utils/delete_confirmation_copy.dart';

void main() {
  test('workout delete copy stays simple when not linked to AI plans', () {
    const workout = WorkoutDetail(
      id: 1,
      title: 'Push Day',
      description: '',
      difficulty: 'BEGINNER',
      category: 'STRENGTH',
      durationMin: 40,
      caloriesBurned: 250,
      createdBy: 1,
      createdFor: null,
      published: false,
      imageUrl: null,
      likeCount: 0,
      dislikeCount: 0,
      createdAt: null,
      aiPlanLinkCount: 0,
      exercises: [],
    );

    expect(
      buildWorkoutDeleteConfirmationMessage(workout),
      'Delete "Push Day"? This cannot be undone.',
    );
  });

  test('workout delete copy warns when linked to AI plans', () {
    const workout = WorkoutDetail(
      id: 1,
      title: 'Push Day',
      description: '',
      difficulty: 'BEGINNER',
      category: 'STRENGTH',
      durationMin: 40,
      caloriesBurned: 250,
      createdBy: 1,
      createdFor: null,
      published: false,
      imageUrl: null,
      likeCount: 0,
      dislikeCount: 0,
      createdAt: null,
      aiPlanLinkCount: 2,
      exercises: [],
    );

    final copy = buildWorkoutDeleteConfirmationMessage(workout);
    expect(copy, contains('linked to 2 AI plans'));
    expect(copy, contains('regenerate or adjust the plan later'));
  });

  test('meal plan delete copy stays simple without AI origin', () {
    const plan = NutritionMealPlan(
      id: 1,
      title: 'Lean Week',
      description: null,
      creatorId: 1,
      createdFor: null,
      isPublic: false,
      source: 'MANUAL',
      isCurrent: false,
      isRecommended: false,
      totalCalories: null,
      dietTags: ['NONE'],
      createdAt: null,
      updatedAt: null,
      imageUrl: null,
      sourceAiPlanId: null,
      sourceAiPlanDayNumber: null,
      items: [],
    );

    expect(
      buildMealPlanDeleteConfirmationMessage(plan),
      'Delete "Lean Week"? This cannot be undone.',
    );
  });

  test('meal plan delete copy warns when linked to an AI plan', () {
    const plan = NutritionMealPlan(
      id: 1,
      title: 'Lean Week',
      description: null,
      creatorId: 1,
      createdFor: null,
      isPublic: false,
      source: 'AI_GENERATED',
      isCurrent: true,
      isRecommended: true,
      totalCalories: null,
      dietTags: ['NONE'],
      createdAt: null,
      updatedAt: null,
      imageUrl: null,
      sourceAiPlanId: 42,
      sourceAiPlanDayNumber: 3,
      items: [],
    );

    expect(
      buildMealPlanDeleteConfirmationMessage(plan),
      contains('linked to an AI plan'),
    );
  });
}
