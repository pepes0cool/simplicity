import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/models/nutrition.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/widgets/home/home_design.dart';

class HomeSummaryCard extends StatefulWidget {
  final Color cardColor;
  final VoidCallback? onLogFoodTap;

  const HomeSummaryCard({
    super.key,
    required this.cardColor,
    this.onLogFoodTap,
  });

  @override
  State<HomeSummaryCard> createState() => _HomeSummaryCardState();
}

class _HomeSummaryCardState extends State<HomeSummaryCard> {
  DailyNutritionSummary? _summary;

  @override
  void initState() {
    super.initState();
    ApiService.nutritionChanges.addListener(_handleNutritionChanged);
    _loadSummary();
  }

  @override
  void dispose() {
    ApiService.nutritionChanges.removeListener(_handleNutritionChanged);
    super.dispose();
  }

  Future<void> _loadSummary() async {
    try {
      final diary = await ApiService.getDailyNutritionDiary(
        date: DateTime.now(),
      );
      if (!mounted) return;
      setState(() => _summary = diary.summary);
    } catch (_) {
      if (!mounted) return;
      setState(() => _summary = null);
    }
  }

  void _handleNutritionChanged() {
    _loadSummary();
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    final caloriesConsumed = summary?.caloriesConsumed ?? 0;
    final caloriesPlanned = summary?.caloriesPlanned ?? 0;
    final caloriesBurned = summary?.caloriesBurned ?? 0;
    final netCalories =
        summary?.netCalories ?? (caloriesConsumed - caloriesBurned);
    final caloriesRemaining =
        summary?.caloriesRemaining ??
        (caloriesPlanned > 0 ? caloriesPlanned - netCalories : 0);
    final caloriesHasPlan = caloriesPlanned > 0;
    final headlineCalories = caloriesHasPlan
        ? math.max(caloriesRemaining, 0)
        : netCalories;
    final headlineLabel = caloriesHasPlan ? 'left' : 'net';
    final calorieBaseline = math.max(math.max(caloriesPlanned, netCalories), 1);
    final caloriesPercent = (netCalories / calorieBaseline).clamp(0.0, 1.0);

    final carbsConsumed = summary?.carbsConsumed ?? 0;
    final carbsPlanned = summary?.carbsPlanned ?? 0;
    final proteinConsumed = summary?.proteinConsumed ?? 0;
    final proteinPlanned = summary?.proteinPlanned ?? 0;
    final fatConsumed = summary?.fatConsumed ?? 0;
    final fatPlanned = summary?.fatPlanned ?? 0;
    final hasNutritionData =
        caloriesConsumed > 0 ||
        caloriesPlanned > 0 ||
        carbsConsumed > 0 ||
        proteinConsumed > 0 ||
        fatConsumed > 0;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: widget.cardColor,
        borderRadius: BorderRadius.circular(AppRadii.r15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Today’s summary', style: homeTextStyle(size: 16)),
          const SizedBox(height: AppSpacing.s18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SvgPicture.asset(
                    Assets.images.meal.caloriesRed.path,
                    width: 16,
                    height: 16,
                  ),
                  const SizedBox(width: AppSpacing.s6),
                  Text(
                    'Calories',
                    style: homeTextStyle(
                      size: 13,
                      weight: FontWeight.w600,
                      color: AppColors.primaryAccent,
                      height: 1.22,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${caloriesConsumed.round()} eaten',
                    style: const TextStyle(
                      fontSize: 12,
                      color: homeSoftTextColor,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  Text(
                    '${caloriesBurned.round()} burned',
                    style: const TextStyle(
                      fontSize: 12,
                      color: homeSoftTextColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                headlineCalories.round().toString(),
                style: homeTextStyle(
                  size: 24,
                  weight: FontWeight.w700,
                  height: 1.4,
                ),
              ),
              const SizedBox(width: AppSpacing.s6),
              Text(headlineLabel, style: homeTextStyle(size: 15)),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          LinearPercentIndicator(
            padding: EdgeInsets.zero,
            lineHeight: 8,
            percent: caloriesPercent,
            backgroundColor: const Color(0x33F8133C),
            progressColor: AppColors.primaryAccent,
            barRadius: const Radius.circular(AppRadii.r410),
          ),
          const SizedBox(height: AppSpacing.md),
          Text('Macronutrients', style: homeTextStyle(size: 15)),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _MacroStat(
                  color: const Color(0xFF8AC926),
                  label: 'Carbs',
                  valueText:
                      '${carbsConsumed.round()}/${_macroTargetText(carbsPlanned)}g',
                  percent: _macroPercent(carbsConsumed, carbsPlanned),
                  assetPath: Assets.images.meal.caloriesGreen.path,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _MacroStat(
                  color: const Color(0xFFFFCA3A),
                  label: 'Protein',
                  valueText:
                      '${proteinConsumed.round()}/${_macroTargetText(proteinPlanned)}g',
                  percent: _macroPercent(proteinConsumed, proteinPlanned),
                  assetPath: Assets.images.meal.protein.path,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _MacroStat(
                  color: const Color(0xFF1D88FE),
                  label: 'Fat',
                  valueText:
                      '${fatConsumed.round()}/${_macroTargetText(fatPlanned)}g',
                  percent: _macroPercent(fatConsumed, fatPlanned),
                  assetPath: Assets.images.meal.fat.path,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (!hasNutritionData) ...[
            _NutritionEmptyState(onTap: widget.onLogFoodTap),
            const SizedBox(height: AppSpacing.md),
          ],
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onLogFoodTap,
              borderRadius: BorderRadius.circular(AppRadii.md),
              child: Container(
                width: double.infinity,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primaryAccent,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "Log today's food",
                      style: homeTextStyle(size: 16, weight: FontWeight.w600),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    const Icon(
                      Icons.edit_outlined,
                      color: Colors.white,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _macroTargetText(double planned) {
    if (planned <= 0) {
      return '0';
    }
    return planned.round().toString();
  }

  double _macroPercent(double consumed, double planned) {
    final baseline = planned > 0 ? planned : math.max(consumed, 1);
    return (consumed / baseline).clamp(0.0, 1.0);
  }
}

class _NutritionEmptyState extends StatelessWidget {
  final VoidCallback? onTap;

  const _NutritionEmptyState({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.primaryAccent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                ),
                child: const Icon(
                  Icons.restaurant_menu_rounded,
                  color: AppColors.primaryAccent,
                  size: 18,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      'No nutrition data yet',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Log your first meal to unlock today’s targets.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 12,
                        color: homeMutedTextColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              const Icon(
                Icons.arrow_forward_rounded,
                color: Colors.white54,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MacroStat extends StatelessWidget {
  final Color color;
  final String label;
  final String valueText;
  final double percent;
  final String assetPath;

  const _MacroStat({
    required this.color,
    required this.label,
    required this.valueText,
    required this.percent,
    required this.assetPath,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SvgPicture.asset(assetPath, width: 16, height: 16),
            const SizedBox(width: AppSpacing.s6),
            Text(
              label,
              style: homeTextStyle(
                size: 13,
                weight: FontWeight.w600,
                color: color,
                height: 1.22,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s6),
        Text(
          valueText,
          style: homeTextStyle(size: 15, weight: FontWeight.w700, height: 1.22),
        ),
        const SizedBox(height: AppSpacing.s6),
        LinearPercentIndicator(
          padding: EdgeInsets.zero,
          lineHeight: 3,
          percent: percent.clamp(0.0, 1.0),
          backgroundColor: Colors.black,
          progressColor: color,
          barRadius: const Radius.circular(AppRadii.xs),
        ),
      ],
    );
  }
}
