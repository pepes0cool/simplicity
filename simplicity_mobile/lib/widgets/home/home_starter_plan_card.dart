import 'package:flutter/material.dart';
import 'package:simplicity_mobile/screens/workout_detail_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/utils/friendly_error_message.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/widgets/home/home_design.dart';

class HomeStarterPlanCard extends StatefulWidget {
  final Color cardColor;
  final VoidCallback? onOpenMeals;

  const HomeStarterPlanCard({
    super.key,
    required this.cardColor,
    this.onOpenMeals,
  });

  @override
  State<HomeStarterPlanCard> createState() => _HomeStarterPlanCardState();
}

class _HomeStarterPlanCardState extends State<HomeStarterPlanCard> {
  bool _isGenerating = false;
  StarterPlanResult? _lastPlan;

  Future<void> _generatePlan() async {
    if (_isGenerating) return;
    setState(() => _isGenerating = true);
    try {
      final result = await ApiService.generateStarterPlan();
      if (!mounted) return;
      setState(() {
        _lastPlan = result;
        _isGenerating = false;
      });
      _showCreatedMessage(result);
      await Navigator.of(context).push(
        softFadeSlideRoute(WorkoutDetailScreen(workoutId: result.workoutId)),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isGenerating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback: 'Unable to generate a starter plan. Please try again.',
            ),
          ),
        ),
      );
    }
  }

  void _showCreatedMessage(StarterPlanResult result) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Starter workout and meal plan created. Target: ${result.calories} kcal, ${result.proteinG}g protein.',
        ),
        action: widget.onOpenMeals == null
            ? null
            : SnackBarAction(
                label: 'Meal Plans',
                onPressed: widget.onOpenMeals!,
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final plan = _lastPlan;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: widget.cardColor,
        borderRadius: BorderRadius.circular(AppRadii.r15),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: const Icon(
                  Icons.auto_fix_high_rounded,
                  color: AppColors.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Starter plan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: homeTextStyle(size: 16, weight: FontWeight.w800),
                    ),
                    const SizedBox(height: AppSpacing.s3),
                    Text(
                      plan == null
                          ? 'Create a workout and meal plan from your profile.'
                          : '${plan.calories} kcal · ${plan.proteinG}g protein',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: homeTextStyle(size: 12, color: homeMutedTextColor),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (plan != null && plan.rationale.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              plan.rationale,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: homeTextStyle(size: 12, color: homeSoftTextColor),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _isGenerating ? null : _generatePlan,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.sm,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                  ),
                  icon: _isGenerating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.bolt_rounded, size: 18),
                  label: Text(
                    _isGenerating ? 'Generating...' : 'Generate starter plan',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              if (plan != null && widget.onOpenMeals != null) ...[
                const SizedBox(width: AppSpacing.sm),
                IconButton(
                  onPressed: widget.onOpenMeals,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.08),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                  ),
                  icon: const Icon(Icons.restaurant_menu_rounded, size: 18),
                  tooltip: 'Open meal plans',
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
