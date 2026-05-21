import 'package:flutter/material.dart';
import 'package:simplicity_mobile/screens/subscription_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';

const premiumFeatureAiPlanGeneration = 'ai_plan_generation';
const premiumFeatureAiMealGeneration = 'ai_meal_generation';
const premiumFeatureAiFormCheck = 'ai_form_check';
const premiumFeatureAiPersonalizationApply = 'ai_personalization_apply';

Future<bool> ensurePremiumFeatureAccess(
  BuildContext context, {
  required String featureKey,
  required String sourceLabel,
}) async {
  try {
    final entitlements = await ApiService.getMyEntitlements(forceRefresh: true);
    if (entitlements.hasFeatureAccess(featureKey)) {
      return true;
    }
    if (!context.mounted) return false;

    final unlocked = await Navigator.of(context).push<bool>(
      softFadeSlideRoute(
        SubscriptionScreen(
          requiredFeatureKey: featureKey,
          sourceLabel: sourceLabel,
          autoCloseOnSuccess: true,
        ),
      ),
    );
    return unlocked == true;
  } on ApiException catch (error) {
    if (!context.mounted) return false;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(error.message)));
    return false;
  } catch (error) {
    if (!context.mounted) return false;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Unable to check your access right now. $error')),
    );
    return false;
  }
}
