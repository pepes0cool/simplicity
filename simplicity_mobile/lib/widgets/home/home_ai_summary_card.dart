import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/models/ai_plan.dart';
import 'package:simplicity_mobile/models/nutrition.dart';
import 'package:simplicity_mobile/screens/ai_onboarding_screen.dart';
import 'package:simplicity_mobile/screens/ai_plan_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/services/ai_personalization_service.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';

class HomeAiSummaryCard extends StatefulWidget {
  final Color cardColor;

  const HomeAiSummaryCard({super.key, required this.cardColor});

  @override
  State<HomeAiSummaryCard> createState() => _HomeAiSummaryCardState();
}

class _HomeAiSummaryCardState extends State<HomeAiSummaryCard> {
  bool _loading = false;
  DailyNutritionSummary? _diarySummary;

  @override
  void initState() {
    super.initState();
    ApiService.nutritionChanges.addListener(_handleNutritionChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _ensurePlan();
      _loadDiarySummary();
    });
  }

  @override
  void dispose() {
    ApiService.nutritionChanges.removeListener(_handleNutritionChanged);
    super.dispose();
  }

  Future<void> _ensurePlan() async {
    if (AiPersonalizationService.cachedPlan != null) return;
    setState(() => _loading = true);
    if (AiPersonalizationService.cachedProfile == null) {
      final remoteProfile = await ApiService.fetchUserProfile();
      if (remoteProfile != null) {
        AiPersonalizationService.hydrateFromSignup(remoteProfile);
      }
    }
    await AiPersonalizationService.generatePlan();
    if (!mounted) return;
    setState(() => _loading = false);
    // plan cached; summary will render without forcing user action.
  }

  Future<void> _loadDiarySummary() async {
    try {
      final diary = await ApiService.getDailyNutritionDiary(
        date: DateTime.now(),
      );
      if (!mounted) return;
      setState(() => _diarySummary = diary.summary);
    } catch (_) {
      if (!mounted) return;
      setState(() => _diarySummary = null);
    }
  }

  void _handleNutritionChanged() {
    _loadDiarySummary();
  }

  Future<void> _startOrGenerate() async {
    if (AiPersonalizationService.cachedPlan != null) {
      Navigator.of(context).push(
        softFadeSlideRoute(
          AiPlanScreen(plan: AiPersonalizationService.cachedPlan!),
        ),
      );
      return;
    }
    await _ensurePlan();
    if (!mounted) return;
    if (AiPersonalizationService.cachedPlan != null) {
      Navigator.of(context).push(
        softFadeSlideRoute(
          AiPlanScreen(plan: AiPersonalizationService.cachedPlan!),
        ),
      );
    } else {
      Navigator.of(
        context,
      ).push(softFadeSlideRoute(const AiOnboardingScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return _buildLoading();
    final plan = AiPersonalizationService.cachedPlan;
    if (plan == null) {
      return _buildCta(context);
    }
    return _buildSummary(context, plan);
  }

  Widget _buildLoading() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: widget.cardColor,
        borderRadius: BorderRadius.circular(AppRadii.r16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.32),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: const [
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
            ),
          ),
          SizedBox(width: AppSpacing.sm),
          Text(
            'Generating your AI plan...',
            style: TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCta(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: widget.cardColor,
        borderRadius: BorderRadius.circular(AppRadii.r16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.32),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'Build my AI plan',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: AppSpacing.s6),
                Text(
                  '2-minute wizard that tailors calories, training split, and weekly sessions.',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.md),
              ),
            ),
            onPressed: _startOrGenerate,
            child: const Text(
              'Start',
              style: TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummary(BuildContext context, AiPlan plan) {
    final plannedCalories = _diarySummary?.caloriesPlanned ?? 0;
    final plannedProtein = _diarySummary?.proteinPlanned ?? 0;
    final displayedCalories = plannedCalories > 0
        ? plannedCalories.round().toString()
        : plan.targets.calories.toString();
    final displayedProtein = plannedProtein > 0
        ? '${plannedProtein.round()}g'
        : '${plan.targets.protein}g';

    return GestureDetector(
      onTap: () {
        Navigator.of(
          context,
        ).push(softFadeSlideRoute(AiPlanScreen(plan: plan)));
      },
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: widget.cardColor,
          borderRadius: BorderRadius.circular(AppRadii.r16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.32),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.bolt, color: Colors.white, size: 18),
                SizedBox(width: AppSpacing.xs),
                Text(
                  'AI Summary',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s10),
            ...plan.insights
                .take(3)
                .map(
                  (text) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '• ',
                          style: TextStyle(color: Colors.white70),
                        ),
                        Expanded(
                          child: Text(
                            text,
                            style: const TextStyle(
                              fontFamily: 'Barlow',
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            const SizedBox(height: AppSpacing.s10),
            Row(
              children: [
                _kpi('kcal', displayedCalories),
                const SizedBox(width: AppSpacing.s10),
                _kpi('protein', displayedProtein),
                const SizedBox(width: AppSpacing.s10),
                _kpi('sessions', plan.weeklyPlan.length.toString()),
                const Spacer(),
                const Icon(Icons.chevron_right, color: Colors.white70),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _kpi(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s10,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white54,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
