import '../models/nutrition.dart';
import '../models/workout.dart';

String buildWorkoutDeleteConfirmationMessage(WorkoutDetail workout) {
  final title = workout.title.trim();
  if (workout.aiPlanLinkCount <= 0) {
    return 'Delete "$title"? This cannot be undone.';
  }

  final linkedPlans = workout.aiPlanLinkCount == 1
      ? 'an AI plan'
      : '${workout.aiPlanLinkCount} AI plans';
  return '"$title" is linked to $linkedPlans. Deleting it will remove or invalidate that link, and you may need to regenerate or adjust the plan later. This cannot be undone.';
}

String buildMealPlanDeleteConfirmationMessage(NutritionMealPlan plan) {
  final title = plan.title.trim();
  if (plan.sourceAiPlanId == null) {
    return 'Delete "$title"? This cannot be undone.';
  }

  return '"$title" is linked to an AI plan. Deleting it will remove or invalidate that link, and you may need to regenerate or adjust the plan later. This cannot be undone.';
}
