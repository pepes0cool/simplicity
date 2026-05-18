import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/ai_backend_plan.dart';
import 'package:simplicity_mobile/models/exercise.dart';
import 'package:simplicity_mobile/models/nutrition.dart';
import 'package:simplicity_mobile/screens/workout_detail_screen.dart';
import 'package:simplicity_mobile/screens/workout_screen.dart';
import 'package:simplicity_mobile/services/ai_plan_sync_service.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/utils/friendly_error_message.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/widgets/ai_plan/ai_adjust_sheet.dart';
import 'package:simplicity_mobile/widgets/ai_plan/ai_day_detail.dart';
import 'package:simplicity_mobile/widgets/ai_plan/ai_day_strip.dart';
import 'package:simplicity_mobile/widgets/ai_plan/ai_macro_row.dart';

class AiPlanScreen extends StatefulWidget {
  final AiBackendPlan plan;

  const AiPlanScreen({super.key, required this.plan});

  @override
  State<AiPlanScreen> createState() => _AiPlanScreenState();
}

class _AiPlanScreenState extends State<AiPlanScreen> {
  late AiBackendPlan _plan;
  List<AiPlanSummary> _planSummaries = const [];
  bool _loadingCalendar = false;
  bool _calendarFailed = false;
  bool _loadingPlanSummaries = false;
  bool _switchingPlan = false;
  int _selectedIdx = 0;
  final Map<int, AiPlanWorkout> _workoutOverrides = {};
  final Map<int, AiPlanMeal> _mealOverrides = {};

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  void initState() {
    super.initState();
    _plan = widget.plan;
    _selectedIdx = _todayIndex;
    _loadPlanSummaries();
    if (_plan.days.isEmpty) _loadCalendar();
  }

  int get _todayIndex {
    if (_plan.days.isEmpty) return 0;
    final today = DateTime.now();
    for (int i = 0; i < _plan.days.length; i++) {
      final d = _plan.days[i];
      if (d.date.year == today.year &&
          d.date.month == today.month &&
          d.date.day == today.day) {
        return i;
      }
    }
    return 0;
  }

  Future<void> _loadCalendar() async {
    setState(() {
      _loadingCalendar = true;
      _calendarFailed = false;
    });
    try {
      final full = await ApiService.getAiPlanCalendar(_plan.id);
      if (!mounted) return;
      setState(() {
        _plan = full;
        _selectedIdx = _todayIndex;
        _loadingCalendar = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingCalendar = false;
        _calendarFailed = true;
      });
    }
  }

  Future<void> _loadPlanSummaries({bool forceRefresh = false}) async {
    if (_loadingPlanSummaries) return;
    setState(() => _loadingPlanSummaries = true);
    try {
      final plans = await ApiService.listAiPlans(forceRefresh: forceRefresh);
      if (!mounted) return;
      setState(() {
        _planSummaries = plans;
        _loadingPlanSummaries = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingPlanSummaries = false);
    }
  }

  Future<void> _openAdjust() async {
    final updated = await showAiAdjustSheet(context, _plan);
    if (!mounted || updated == null) return;
    setState(() {
      _plan = updated;
      _selectedIdx = 0;
    });
    await _loadPlanSummaries(forceRefresh: true);
    if (_plan.days.isEmpty) _loadCalendar();
  }

  Future<void> _openPlanPicker() async {
    final summaries = _planSummaries;
    if (_loadingPlanSummaries || summaries.isEmpty) {
      await _loadPlanSummaries(forceRefresh: true);
    }
    if (!mounted || _planSummaries.isEmpty) return;

    final selected = await showModalBottomSheet<AiPlanSummary>(
      context: context,
      backgroundColor: AppColors.sheetBackground,
      builder: (context) =>
          _PlanPickerSheet(plans: _planSummaries, currentPlanId: _plan.id),
    );
    if (!mounted || selected == null || selected.id == _plan.id) return;

    setState(() => _switchingPlan = true);
    try {
      final nextPlan = await ApiService.setCurrentAiPlan(selected.id);
      if (!mounted) return;
      setState(() {
        _plan = nextPlan;
        _selectedIdx = _todayIndex;
        _calendarFailed = false;
        _workoutOverrides.clear();
        _mealOverrides.clear();
        _switchingPlan = false;
      });
      await _loadPlanSummaries(forceRefresh: true);
      if (_plan.days.isEmpty) {
        await _loadCalendar();
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _switchingPlan = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback: 'Unable to switch AI plan. Please try again.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _syncWorkout(AiPlanDay day) async {
    try {
      await AiPlanSyncService.seedWorkoutBuilder(day);
      if (!mounted) return;
      await Navigator.of(
        context,
      ).push(softFadeSlideRoute(const WorkoutScreen()));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback: 'Unable to sync workout. Please try again.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _openWorkout(AiPlanWorkout workout) async {
    if (workout.workoutId <= 0) return;
    await Navigator.of(context).push(
      softFadeSlideRoute(WorkoutDetailScreen(workoutId: workout.workoutId)),
    );
  }

  Future<void> _syncMeals(AiPlanDay day) async {
    try {
      final createdPlan = await AiPlanSyncService.createLinkedMealPlanForDay(
        aiPlanId: _plan.id,
        day: day,
        title: '${_plan.title} • Day ${day.dayNumber}',
        description:
            'Linked to ${_plan.title} for ${_months[day.date.month - 1]} ${day.date.day}.',
      );
      await ApiService.applyMealPlan(
        mealPlanId: createdPlan.id,
        startDate: day.date,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Meal plan created and scheduled for ${_months[day.date.month - 1]} ${day.date.day}.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback: 'Unable to sync meals. Please try again.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _replaceWorkout(AiPlanDay day, AiPlanWorkout workout) async {
    final options = await AiPlanSyncService.suggestReplacementExercises(
      day: day,
      currentWorkout: workout,
    );
    if (!mounted || options.isEmpty) return;
    final selected = await showModalBottomSheet<ExerciseSummary>(
      context: context,
      backgroundColor: AppColors.sheetBackground,
      builder: (context) => _ReplacementSheet<ExerciseSummary>(
        title: 'Replace workout block',
        subtitle: 'Ranked from your past replacements and day focus.',
        items: options,
        itemBuilder: (exercise) => ListTile(
          title: Text(
            exercise.name,
            style: const TextStyle(color: Colors.white),
          ),
          subtitle: Text(
            [
              exercise.category,
              exercise.equipment,
            ].whereType<String>().where((e) => e.isNotEmpty).join(' • '),
            style: const TextStyle(color: Colors.white54),
          ),
          trailing: const Icon(Icons.chevron_right, color: Colors.white38),
          onTap: () => Navigator.of(context).pop(exercise),
        ),
      ),
    );
    if (!mounted || selected == null) return;
    await AiPlanSyncService.recordExercisePreference(selected);
    setState(() {
      _workoutOverrides[workout.id] = workout.copyWith(
        workoutId: 0,
        title: selected.name,
        category: selected.category ?? workout.category,
        difficulty: selected.level ?? workout.difficulty,
      );
    });
  }

  Future<void> _replaceMeal(AiPlanDay day, AiPlanMeal meal) async {
    final options = await AiPlanSyncService.suggestReplacementFoods(
      day: day,
      currentMeal: meal,
    );
    if (!mounted || options.isEmpty) return;
    final selected = await showModalBottomSheet<FoodSearchItem>(
      context: context,
      backgroundColor: AppColors.sheetBackground,
      builder: (context) => _ReplacementSheet<FoodSearchItem>(
        title: 'Replace meal',
        subtitle: 'Ranked from your past picks and macro fit.',
        items: options,
        itemBuilder: (food) => ListTile(
          title: Text(food.name, style: const TextStyle(color: Colors.white)),
          subtitle: Text(
            '${(food.calories ?? 0).round()} kcal • ${(food.proteinG ?? 0).round()}g protein',
            style: const TextStyle(color: Colors.white54),
          ),
          trailing: const Icon(Icons.chevron_right, color: Colors.white38),
          onTap: () => Navigator.of(context).pop(food),
        ),
      ),
    );
    if (!mounted || selected == null) return;
    await AiPlanSyncService.recordFoodPreference(selected);
    setState(() {
      _mealOverrides[meal.id] = meal.copyWith(
        foodId: selected.id,
        foodName: selected.name,
      );
    });
  }

  AiPlanDay _effectiveDay(AiPlanDay day) {
    return day.copyWith(
      workouts: day.workouts
          .map((workout) => _workoutOverrides[workout.id] ?? workout)
          .toList(growable: false),
      meals: day.meals
          .map((meal) => _mealOverrides[meal.id] ?? meal)
          .toList(growable: false),
    );
  }

  String _goalLabel(String goal) {
    switch (goal) {
      case 'WEIGHT_LOSS':
        return 'Weight Loss';
      case 'MUSCLE_GAIN':
        return 'Muscle Gain';
      case 'GENERAL_FITNESS':
        return 'General Fitness';
      default:
        return goal.replaceAll('_', ' ');
    }
  }

  String _dateRange() {
    final s = _plan.startDate;
    final e = _plan.endDate;
    final sm = _months[(s.month - 1).clamp(0, 11)];
    final em = _months[(e.month - 1).clamp(0, 11)];
    return '$sm ${s.day} – $em ${e.day}';
  }

  @override
  Widget build(BuildContext context) {
    final hasDays = _plan.days.isNotEmpty;
    final selectedDay = hasDays && _selectedIdx < _plan.days.length
        ? _effectiveDay(_plan.days[_selectedIdx])
        : null;

    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      appBar: AppBar(
        backgroundColor: AppColors.screenBackground,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        toolbarHeight: 72,
        iconTheme: const IconThemeData(color: Colors.white),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _plan.title.isNotEmpty ? _plan.title : 'AI Plan',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontWeight: FontWeight.w800,
                color: Colors.white,
                fontSize: 17,
              ),
            ),
            Text(
              _dateRange(),
              style: const TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white54,
                fontSize: 12,
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: _switchingPlan ? null : _openPlanPicker,
            icon: _switchingPlan
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white70,
                    ),
                  )
                : const Icon(
                    Icons.layers_rounded,
                    color: Colors.white70,
                    size: 18,
                  ),
            label: const Text(
              'Plans',
              style: TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white70,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: _openAdjust,
            icon: const Icon(
              Icons.tune_rounded,
              color: AppColors.primary,
              size: 18,
            ),
            label: const Text(
              'Adjust',
              style: TextStyle(
                fontFamily: 'Barlow',
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _OverviewCard(
              plan: _plan,
              goalLabel: _goalLabel(_plan.primaryGoal),
              onOpenPlans: _openPlanPicker,
            ),
            const SizedBox(height: AppSpacing.md),
            if (_loadingCalendar)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.s40),
                child: Center(
                  child: CircularProgressIndicator(
                    color: AppColors.primary,
                    strokeWidth: 2,
                  ),
                ),
              )
            else if (_calendarFailed)
              _RetryButton(onRetry: _loadCalendar)
            else if (hasDays) ...[
              AiDayStrip(
                days: _plan.days,
                selectedIndex: _selectedIdx,
                onDaySelected: (i) => setState(() => _selectedIdx = i),
              ),
              const SizedBox(height: AppSpacing.md),
              if (selectedDay != null)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: _QuickSyncBar(
                    onSyncWorkout: selectedDay.workouts.isEmpty
                        ? null
                        : () => _syncWorkout(selectedDay),
                    onSyncMeals: selectedDay.meals.isEmpty
                        ? null
                        : () => _syncMeals(selectedDay),
                  ),
                ),
              if (selectedDay != null) const SizedBox(height: AppSpacing.md),
              if (selectedDay != null)
                AiDayDetail(
                  day: selectedDay,
                  onOpenWorkout: _openWorkout,
                  onReplaceWorkout: (workout) =>
                      _replaceWorkout(selectedDay, workout),
                  onReplaceMeal: (meal) => _replaceMeal(selectedDay, meal),
                ),
            ],
            const SizedBox(height: AppSpacing.xxl),
          ],
        ),
      ),
    );
  }
}

class _ReplacementSheet<T> extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<T> items;
  final Widget Function(T item) itemBuilder;

  const _ReplacementSheet({
    required this.title,
    required this.subtitle,
    required this.items,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.s14,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              subtitle,
              style: const TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white54,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: items.length,
                separatorBuilder: (_, _) => Divider(
                  color: Colors.white.withValues(alpha: 0.06),
                  height: 1,
                ),
                itemBuilder: (context, index) => itemBuilder(items[index]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickSyncBar extends StatelessWidget {
  final VoidCallback? onSyncWorkout;
  final VoidCallback? onSyncMeals;

  const _QuickSyncBar({required this.onSyncWorkout, required this.onSyncMeals});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Push workouts to the builder and generate a linked meal plan from this day.',
              style: TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white70,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          _SyncPill(
            label: 'Workout',
            icon: Icons.fitness_center_rounded,
            onTap: onSyncWorkout,
          ),
          const SizedBox(width: AppSpacing.xs),
          _SyncPill(
            label: 'Meals',
            icon: Icons.restaurant_rounded,
            onTap: onSyncMeals,
          ),
        ],
      ),
    );
  }
}

class _SyncPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  const _SyncPill({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: Ink(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s10,
          vertical: AppSpacing.s10,
        ),
        decoration: BoxDecoration(
          color: onTap == null
              ? Colors.white.withValues(alpha: 0.05)
              : AppColors.primary.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(AppRadii.pill),
          border: Border.all(
            color: onTap == null
                ? Colors.white.withValues(alpha: 0.08)
                : AppColors.primary.withValues(alpha: 0.24),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: onTap == null ? Colors.white38 : AppColors.primary,
            ),
            const SizedBox(width: AppSpacing.xxs),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: onTap == null ? Colors.white38 : Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverviewCard extends StatelessWidget {
  final AiBackendPlan plan;
  final String goalLabel;
  final VoidCallback onOpenPlans;

  const _OverviewCard({
    required this.plan,
    required this.goalLabel,
    required this.onOpenPlans,
  });

  @override
  Widget build(BuildContext context) {
    final dt = plan.dailyTargets;
    final hasMacros = dt.calories > 0;

    return Container(
      margin: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, 0),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _GoalPill(label: goalLabel),
              if (plan.isRecommended)
                const _MetaPill(label: 'Recommended', color: Color(0xFF1D88FE)),
              if (plan.isCurrent)
                const _MetaPill(label: 'Current', color: AppColors.primary),
              if (plan.sessionsPerWeek > 0)
                _MetaPill(
                  label: '${plan.sessionsPerWeek}×/wk',
                  color: Colors.white54,
                  icon: Icons.event_available_rounded,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          GestureDetector(
            onTap: onOpenPlans,
            child: const Row(
              children: [
                Icon(Icons.swap_horiz_rounded, color: Colors.white54, size: 14),
                SizedBox(width: AppSpacing.xxs),
                Text(
                  'Browse older AI plans and switch which one is current.',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    color: Colors.white54,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (plan.summary.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              plan.summary,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white70,
                fontSize: 13,
              ),
            ),
          ],
          if (hasMacros) ...[
            const SizedBox(height: AppSpacing.sm),
            AiMacroRow(targets: dt),
          ],
        ],
      ),
    );
  }
}

class _GoalPill extends StatelessWidget {
  final String label;
  const _GoalPill({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s10,
        vertical: AppSpacing.s3,
      ),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontFamily: 'Barlow',
          color: AppColors.primary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const _MetaPill({required this.label, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s10,
        vertical: AppSpacing.s3,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, color: color, size: 13),
            const SizedBox(width: AppSpacing.xxs),
          ],
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Barlow',
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanPickerSheet extends StatelessWidget {
  final List<AiPlanSummary> plans;
  final int currentPlanId;

  const _PlanPickerSheet({required this.plans, required this.currentPlanId});

  String _goalLabel(String value) {
    switch (value) {
      case 'WEIGHT_LOSS':
        return 'Weight Loss';
      case 'MUSCLE_GAIN':
        return 'Muscle Gain';
      case 'GENERAL_FITNESS':
        return 'General Fitness';
      default:
        return value.replaceAll('_', ' ');
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.s14,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Your AI plans',
              style: TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            const Text(
              'Keep old plans, compare them, and pick which one is current.',
              style: TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white54,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: plans.length,
                separatorBuilder: (_, _) => Divider(
                  color: Colors.white.withValues(alpha: 0.06),
                  height: 1,
                ),
                itemBuilder: (context, index) {
                  final plan = plans[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      plan.title,
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      [
                        if (plan.primaryGoal.isNotEmpty)
                          _goalLabel(plan.primaryGoal),
                        if (plan.sessionsPerWeek > 0)
                          '${plan.sessionsPerWeek} sessions/wk',
                      ].join(' • '),
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        color: Colors.white54,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (plan.isRecommended)
                          const _MetaPill(
                            label: 'Recommended',
                            color: Color(0xFF1D88FE),
                          ),
                        if (plan.isCurrent) ...[
                          const SizedBox(width: AppSpacing.xs),
                          const _MetaPill(
                            label: 'Current',
                            color: AppColors.primary,
                          ),
                        ],
                        if (!plan.isCurrent && plan.id != currentPlanId)
                          const Padding(
                            padding: EdgeInsets.only(left: AppSpacing.xs),
                            child: Icon(
                              Icons.chevron_right,
                              color: Colors.white38,
                            ),
                          ),
                      ],
                    ),
                    onTap: () => Navigator.of(context).pop(plan),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RetryButton extends StatelessWidget {
  final VoidCallback onRetry;
  const _RetryButton({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s40),
        child: TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh, color: Colors.white70, size: 18),
          label: const Text(
            'Retry loading schedule',
            style: TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white70,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }
}
