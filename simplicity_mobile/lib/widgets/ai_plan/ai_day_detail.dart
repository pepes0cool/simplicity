import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/ai_backend_plan.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/widgets/ai_plan/ai_macro_row.dart';

class AiResolvedMealSlot {
  final AiPlanMeal meal;
  final String title;
  final String sourceLabel;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
  final bool hasDiaryEntries;
  final bool hasLoggedEntries;
  final bool hasPlannedEntries;

  const AiResolvedMealSlot({
    required this.meal,
    required this.title,
    required this.sourceLabel,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.hasDiaryEntries,
    required this.hasLoggedEntries,
    required this.hasPlannedEntries,
  });
}

class AiDayDetail extends StatelessWidget {
  final AiPlanDay day;
  final List<AiResolvedMealSlot>? resolvedMeals;
  final Future<void> Function(AiPlanWorkout workout)? onOpenWorkout;
  final Future<void> Function(AiPlanWorkout workout)? onReplaceWorkout;
  final Future<void> Function(AiPlanMeal meal)? onOpenMeal;
  final Future<void> Function(AiPlanMeal meal)? onReplaceMeal;

  const AiDayDetail({
    super.key,
    required this.day,
    this.resolvedMeals,
    this.onOpenWorkout,
    this.onReplaceWorkout,
    this.onOpenMeal,
    this.onReplaceMeal,
  });

  static const _mealIcons = <String, IconData>{
    'BREAKFAST': Icons.wb_sunny_rounded,
    'LUNCH': Icons.restaurant_rounded,
    'DINNER': Icons.dinner_dining_rounded,
    'SNACK': Icons.coffee_rounded,
  };

  Color _typeColor() {
    switch (day.dayType) {
      case 'WORKOUT':
        return AppColors.primary;
      case 'RECOVERY':
        return const Color(0xFF1D88FE);
      default:
        return Colors.white38;
    }
  }

  String _typeLabel() {
    switch (day.dayType) {
      case 'WORKOUT':
        return 'Workout';
      case 'RECOVERY':
        return 'Recovery';
      default:
        return 'Rest';
    }
  }

  String _mealTimeLabel(String mealTime) {
    switch (mealTime.toUpperCase()) {
      case 'BREAKFAST':
        return 'Breakfast';
      case 'LUNCH':
        return 'Lunch';
      case 'DINNER':
        return 'Dinner';
      case 'SNACK':
        return 'Snack';
      default:
        return mealTime;
    }
  }

  Color _difficultyColor(String diff) {
    switch (diff.toUpperCase()) {
      case 'BEGINNER':
      case 'EASY':
        return AppColors.success;
      case 'INTERMEDIATE':
      case 'MEDIUM':
        return const Color(0xFFFFC857);
      case 'ADVANCED':
      case 'HARD':
        return AppColors.primary;
      default:
        return Colors.white38;
    }
  }

  @override
  Widget build(BuildContext context) {
    final typeColor = _typeColor();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            children: [
              _TypeBadge(label: _typeLabel(), color: typeColor),
              if (day.focus.isNotEmpty) ...[
                const SizedBox(width: AppSpacing.s10),
                Expanded(
                  child: Text(
                    day.focus,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      color: Colors.white70,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: AiMacroRow(targets: day.targets),
        ),
        if (day.workouts.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          _SectionLabel('Workouts'),
          const SizedBox(height: AppSpacing.xs),
          ...day.workouts.map(
            (w) => _WorkoutTile(
              workout: w,
              color: _difficultyColor(w.difficulty),
              onOpen: onOpenWorkout == null || w.workoutId <= 0
                  ? null
                  : () => onOpenWorkout!(w),
              onReplace: onReplaceWorkout == null
                  ? null
                  : () => onReplaceWorkout!(w),
            ),
          ),
        ],
        if (day.meals.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          _SectionLabel('Meals'),
          const SizedBox(height: AppSpacing.xs),
          ...(resolvedMeals ??
                  day.meals.map(
                    (meal) => AiResolvedMealSlot(
                      meal: meal,
                      title: meal.foodName?.isNotEmpty == true
                          ? meal.foodName!
                          : _mealTimeLabel(meal.mealTime),
                      sourceLabel: 'AI target',
                      calories: meal.targetCalories.toDouble(),
                      protein: meal.targetProteinG,
                      carbs: meal.targetCarbsG,
                      fat: meal.targetFatG,
                      hasDiaryEntries: false,
                      hasLoggedEntries: false,
                      hasPlannedEntries: false,
                    ),
                  ))
              .map(
                (slot) => _MealTile(
                  slot: slot,
                  icon:
                      _mealIcons[slot.meal.mealTime.toUpperCase()] ??
                      Icons.restaurant_rounded,
                  onOpen: onOpenMeal == null
                      ? null
                      : () => onOpenMeal!(slot.meal),
                  onReplace: onReplaceMeal == null
                      ? null
                      : () => onReplaceMeal!(slot.meal),
                ),
              ),
        ],
        if (day.workouts.isEmpty && day.meals.isEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: _RestNote(day: day, typeColor: typeColor),
          ),
        ],
      ],
    );
  }
}

class _TypeBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _TypeBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s10,
        vertical: AppSpacing.s3,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Barlow',
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontFamily: 'Barlow',
          color: Colors.white38,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _WorkoutTile extends StatelessWidget {
  final AiPlanWorkout workout;
  final Color color;
  final VoidCallback? onOpen;
  final VoidCallback? onReplace;

  const _WorkoutTile({
    required this.workout,
    required this.color,
    this.onOpen,
    this.onReplace,
  });

  @override
  Widget build(BuildContext context) {
    final tile = Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: const Icon(
              Icons.fitness_center_rounded,
              color: AppColors.primary,
              size: 18,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  workout.title,
                  maxLines: 2,
                  overflow: TextOverflow.fade,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Row(
                  children: [
                    Text(
                      '${workout.durationMin} min',
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                    if (workout.caloriesBurned > 0) ...[
                      const Text(
                        ' · ',
                        style: TextStyle(color: Colors.white38, fontSize: 12),
                      ),
                      Text(
                        '${workout.caloriesBurned} kcal',
                        style: const TextStyle(
                          fontFamily: 'Barlow',
                          color: Colors.white54,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (workout.difficulty.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.s3,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadii.xs),
                  ),
                  child: Text(
                    workout.difficulty,
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      color: color,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              if (onReplace != null) ...[
                const SizedBox(height: AppSpacing.xxs),
                TextButton(onPressed: onReplace, child: const Text('Replace')),
              ] else if (onOpen != null) ...[
                const SizedBox(height: AppSpacing.xxs),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Colors.white38,
                  size: 18,
                ),
              ],
            ],
          ),
        ],
      ),
    );

    if (onOpen == null) return tile;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onOpen,
      child: tile,
    );
  }
}

class _MealTile extends StatelessWidget {
  final AiResolvedMealSlot slot;
  final IconData icon;
  final VoidCallback? onOpen;
  final VoidCallback? onReplace;

  const _MealTile({
    required this.slot,
    required this.icon,
    this.onOpen,
    this.onReplace,
  });

  String get _timeLabel {
    switch (slot.meal.mealTime.toUpperCase()) {
      case 'BREAKFAST':
        return 'Breakfast';
      case 'LUNCH':
        return 'Lunch';
      case 'DINNER':
        return 'Dinner';
      case 'SNACK':
        return 'Snack';
      default:
        return slot.meal.mealTime;
    }
  }

  @override
  Widget build(BuildContext context) {
    final primaryText = slot.title.isNotEmpty ? slot.title : _timeLabel;

    final tile = Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.s10,
      ),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFF1D88FE).withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: Icon(icon, color: const Color(0xFF1D88FE), size: 18),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  primaryText,
                  maxLines: 2,
                  overflow: TextOverflow.fade,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Wrap(
                  spacing: 4.0,
                  runSpacing: 2.0,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      _timeLabel,
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        color: Colors.white38,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Text(
                      '·',
                      style: TextStyle(color: Colors.white38, fontSize: 12),
                    ),
                    Text(
                      '${slot.calories.round()} kcal',
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                    if (slot.protein > 0) ...[
                      const Text(
                        '·',
                        style: TextStyle(color: Colors.white38, fontSize: 12),
                      ),
                      Text(
                        '${slot.protein.round()}g protein',
                        style: const TextStyle(
                          fontFamily: 'Barlow',
                          color: Colors.white54,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const Text(
                      '·',
                      style: TextStyle(color: Colors.white38, fontSize: 12),
                    ),
                    Text(
                      slot.sourceLabel,
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        color: slot.hasLoggedEntries
                            ? AppColors.success
                            : slot.hasPlannedEntries
                            ? AppColors.primary
                            : Colors.white38,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (onReplace != null) ...[
            const SizedBox(width: AppSpacing.xs),
            TextButton(onPressed: onReplace, child: const Text('Replace')),
          ],
          if (onOpen != null) ...[
            const SizedBox(width: AppSpacing.xs),
            const Icon(
              Icons.chevron_right_rounded,
              color: Colors.white38,
              size: 18,
            ),
          ],
        ],
      ),
    );

    if (onOpen == null) return tile;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onOpen,
      child: tile,
    );
  }
}

class _RestNote extends StatelessWidget {
  final AiPlanDay day;
  final Color typeColor;

  const _RestNote({required this.day, required this.typeColor});

  @override
  Widget build(BuildContext context) {
    final note = day.notes.isNotEmpty
        ? day.notes
        : day.isRestDay
        ? 'Rest and recover fully today.'
        : 'Light movement only — walk, stretch, or foam roll.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Icon(
            day.isRestDay
                ? Icons.bedtime_rounded
                : Icons.self_improvement_rounded,
            color: typeColor,
            size: 18,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              note,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white70,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
