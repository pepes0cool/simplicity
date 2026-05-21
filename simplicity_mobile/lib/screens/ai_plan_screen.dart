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
import 'package:simplicity_mobile/widgets/personalization/personalization_suggestions_section.dart';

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
  bool _loadingDiary = false;
  int _selectedIdx = 0;
  DailyNutritionDiary? _selectedDayDiary;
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
    if (_plan.days.isEmpty) {
      _loadCalendar();
    } else {
      _loadSelectedDayDiary();
    }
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
        _selectedDayDiary = null;
        _loadingCalendar = false;
      });
      await _loadSelectedDayDiary();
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

  Future<void> _loadSelectedDayDiary() async {
    if (_plan.days.isEmpty || _selectedIdx >= _plan.days.length) return;
    final day = _plan.days[_selectedIdx];
    setState(() => _loadingDiary = true);
    try {
      final diary = await ApiService.getDailyNutritionDiary(date: day.date);
      if (!mounted) return;
      final stillSelected =
          _plan.days.isNotEmpty &&
          _selectedIdx < _plan.days.length &&
          _plan.days[_selectedIdx].date == day.date;
      if (!stillSelected) return;
      setState(() {
        _selectedDayDiary = diary;
        _loadingDiary = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _selectedDayDiary = null;
        _loadingDiary = false;
      });
    }
  }

  Future<void> _openAdjust() async {
    final updated = await showAiAdjustSheet(context, _plan);
    if (!mounted || updated == null) return;
    setState(() {
      _plan = updated;
      _selectedIdx = 0;
      _selectedDayDiary = null;
    });
    await _loadPlanSummaries(forceRefresh: true);
    if (_plan.days.isEmpty) {
      _loadCalendar();
    } else {
      await _loadSelectedDayDiary();
    }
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
        _selectedDayDiary = null;
        _switchingPlan = false;
      });
      await _loadPlanSummaries(forceRefresh: true);
      if (_plan.days.isEmpty) {
        await _loadCalendar();
      } else {
        await _loadSelectedDayDiary();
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

  Future<void> _openMealDetail(AiPlanDay day, AiPlanMeal meal) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.sheetBackground,
      builder: (context) => _AiMealDetailSheet(
        day: day,
        meal: meal,
        onChanged: _loadSelectedDayDiary,
      ),
    );
    await _loadSelectedDayDiary();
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
      await _loadSelectedDayDiary();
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

  Future<void> _openMealPlans(AiPlanDay day) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.sheetBackground,
      builder: (context) => _AiDayMealPlansSheet(
        aiPlanId: _plan.id,
        day: day,
        onChanged: _loadSelectedDayDiary,
      ),
    );
    await _loadSelectedDayDiary();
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

  List<AiResolvedMealSlot> _resolvedMealSlots(AiPlanDay day) {
    return day.meals
        .map((meal) {
          final mealTime = meal.mealTime.toUpperCase();
          final entries =
              _selectedDayDiary?.meals
                  .where((group) => group.mealTime.toUpperCase() == mealTime)
                  .expand((group) => group.items)
                  .toList(growable: false) ??
              const <NutritionLogEntry>[];
          if (entries.isNotEmpty) {
            final calories = entries.fold<double>(
              0,
              (sum, item) => sum + item.calories,
            );
            final protein = entries.fold<double>(
              0,
              (sum, item) => sum + item.protein,
            );
            final carbs = entries.fold<double>(
              0,
              (sum, item) => sum + item.carbs,
            );
            final fat = entries.fold<double>(0, (sum, item) => sum + item.fat);
            final hasLogged = entries.any((entry) => entry.status == 'LOGGED');
            final hasPlanned = entries.any(
              (entry) => entry.status == 'PLANNED',
            );
            return AiResolvedMealSlot(
              meal: meal,
              title: entries.length == 1
                  ? entries.first.name
                  : '${entries.first.name} + ${entries.length - 1} more',
              sourceLabel: hasLogged ? 'Logged' : 'Planned',
              calories: calories,
              protein: protein,
              carbs: carbs,
              fat: fat,
              hasDiaryEntries: true,
              hasLoggedEntries: hasLogged,
              hasPlannedEntries: hasPlanned,
            );
          }
          return AiResolvedMealSlot(
            meal: meal,
            title: meal.foodName?.isNotEmpty == true
                ? meal.foodName!
                : _mealTimeLabel(meal.mealTime),
            sourceLabel: _loadingDiary ? 'Checking diary' : 'AI target',
            calories: meal.targetCalories.toDouble(),
            protein: meal.targetProteinG,
            carbs: meal.targetCarbsG,
            fat: meal.targetFatG,
            hasDiaryEntries: false,
            hasLoggedEntries: false,
            hasPlannedEntries: false,
          );
        })
        .toList(growable: false);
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
            const PersonalizationSuggestionsSection(showHistory: true),
            const SizedBox(height: AppSpacing.lg),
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
                onDaySelected: (i) {
                  setState(() {
                    _selectedIdx = i;
                    _selectedDayDiary = null;
                  });
                  _loadSelectedDayDiary();
                },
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
                    onManageMeals: selectedDay.meals.isEmpty
                        ? null
                        : () => _openMealPlans(selectedDay),
                  ),
                ),
              if (selectedDay != null) const SizedBox(height: AppSpacing.md),
              if (selectedDay != null)
                AiDayDetail(
                  day: selectedDay,
                  resolvedMeals: _resolvedMealSlots(selectedDay),
                  onOpenWorkout: _openWorkout,
                  onReplaceWorkout: (workout) =>
                      _replaceWorkout(selectedDay, workout),
                  onOpenMeal: (meal) => _openMealDetail(selectedDay, meal),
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

class _AiMealDetailSheet extends StatefulWidget {
  final AiPlanDay day;
  final AiPlanMeal meal;
  final VoidCallback onChanged;

  const _AiMealDetailSheet({
    required this.day,
    required this.meal,
    required this.onChanged,
  });

  @override
  State<_AiMealDetailSheet> createState() => _AiMealDetailSheetState();
}

class _AiMealDetailSheetState extends State<_AiMealDetailSheet> {
  DailyNutritionDiary? _diary;
  bool _loading = true;
  final Set<int> _consumingLogIds = {};

  @override
  void initState() {
    super.initState();
    _loadDiary();
  }

  Future<void> _loadDiary() async {
    setState(() => _loading = true);
    try {
      final diary = await ApiService.getDailyNutritionDiary(
        date: widget.day.date,
      );
      if (!mounted) return;
      setState(() {
        _diary = diary;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _diary = null;
        _loading = false;
      });
    }
  }

  List<NutritionLogEntry> get _entries {
    final mealTime = widget.meal.mealTime.toUpperCase();
    return _diary?.meals
            .where((group) => group.mealTime.toUpperCase() == mealTime)
            .expand((group) => group.items)
            .toList(growable: false) ??
        const <NutritionLogEntry>[];
  }

  Future<void> _consume(NutritionLogEntry entry) async {
    if (entry.status != 'PLANNED' || _consumingLogIds.contains(entry.id)) {
      return;
    }
    setState(() => _consumingLogIds.add(entry.id));
    try {
      final logged = await ApiService.consumePlannedLog(entry.id);
      await _loadDiary();
      widget.onChanged();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${logged.name} marked as eaten.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback: 'Unable to mark this meal as eaten. Please try again.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _consumingLogIds.remove(entry.id));
      }
    }
  }

  String get _mealLabel {
    switch (widget.meal.mealTime.toUpperCase()) {
      case 'BREAKFAST':
        return 'Breakfast';
      case 'LUNCH':
        return 'Lunch';
      case 'DINNER':
        return 'Dinner';
      case 'SNACK':
        return 'Snack';
      default:
        return widget.meal.mealTime;
    }
  }

  @override
  Widget build(BuildContext context) {
    final entries = _entries;
    final calories = entries.fold<double>(
      0,
      (sum, item) => sum + item.calories,
    );
    final protein = entries.fold<double>(0, (sum, item) => sum + item.protein);
    final carbs = entries.fold<double>(0, (sum, item) => sum + item.carbs);
    final fat = entries.fold<double>(0, (sum, item) => sum + item.fat);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.s14,
          AppSpacing.md,
          AppSpacing.md + bottomInset,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _mealLabel,
                        style: const TextStyle(
                          fontFamily: 'Barlow',
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        'Day ${widget.day.dayNumber} • AI plan meal detail',
                        style: const TextStyle(
                          fontFamily: 'Barlow',
                          color: Colors.white54,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _MealMacroSummary(
              calories: entries.isEmpty
                  ? widget.meal.targetCalories.toDouble()
                  : calories,
              protein: entries.isEmpty ? widget.meal.targetProteinG : protein,
              carbs: entries.isEmpty ? widget.meal.targetCarbsG : carbs,
              fat: entries.isEmpty ? widget.meal.targetFatG : fat,
            ),
            const SizedBox(height: AppSpacing.md),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                child: Center(
                  child: CircularProgressIndicator(
                    color: AppColors.primary,
                    strokeWidth: 2,
                  ),
                ),
              )
            else if (entries.isEmpty)
              _EmptyMealLogHint(mealName: widget.meal.foodName)
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: entries.length,
                  separatorBuilder: (_, _) => Divider(
                    color: Colors.white.withValues(alpha: 0.06),
                    height: 1,
                  ),
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    return _FoodLogTile(
                      entry: entry,
                      consuming: _consumingLogIds.contains(entry.id),
                      onOpen: () => _openFoodDetail(context, entry),
                      onConsume: entry.status == 'PLANNED'
                          ? () => _consume(entry)
                          : null,
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openFoodDetail(
    BuildContext context,
    NutritionLogEntry entry,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.sheetBackground,
      builder: (context) => _FoodDetailSheet(entry: entry),
    );
  }
}

class _MealMacroSummary extends StatelessWidget {
  final double calories;
  final double protein;
  final double carbs;
  final double fat;

  const _MealMacroSummary({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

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
          _MacroStat(label: 'Calories', value: calories.round().toString()),
          _MacroStat(label: 'Protein', value: '${protein.round()}g'),
          _MacroStat(label: 'Carbs', value: '${carbs.round()}g'),
          _MacroStat(label: 'Fat', value: '${fat.round()}g'),
        ],
      ),
    );
  }
}

class _MacroStat extends StatelessWidget {
  final String label;
  final String value;

  const _MacroStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white38,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _FoodLogTile extends StatelessWidget {
  final NutritionLogEntry entry;
  final bool consuming;
  final VoidCallback onOpen;
  final VoidCallback? onConsume;

  const _FoodLogTile({
    required this.entry,
    required this.consuming,
    required this.onOpen,
    required this.onConsume,
  });

  @override
  Widget build(BuildContext context) {
    final logged = entry.status == 'LOGGED';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onOpen,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: entry.imageUrl == null || entry.imageUrl!.isEmpty
            ? Container(
                width: 44,
                height: 44,
                color: Colors.white.withValues(alpha: 0.06),
                child: const Icon(
                  Icons.restaurant_rounded,
                  color: Colors.white38,
                  size: 20,
                ),
              )
            : Image.network(
                entry.imageUrl!,
                width: 44,
                height: 44,
                fit: BoxFit.cover,
              ),
      ),
      title: Text(
        entry.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontFamily: 'Barlow',
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
      subtitle: Text(
        '${entry.calories.round()} kcal • ${entry.protein.round()}g protein',
        style: const TextStyle(
          fontFamily: 'Barlow',
          color: Colors.white54,
          fontSize: 12,
        ),
      ),
      trailing: onConsume == null
          ? _StatusPill(label: logged ? 'Eaten' : entry.status)
          : TextButton(
              onPressed: consuming ? null : onConsume,
              child: consuming
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        color: Colors.white70,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text('Mark eaten'),
            ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String label;

  const _StatusPill({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.s3,
      ),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'Barlow',
          color: AppColors.success,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _EmptyMealLogHint extends StatelessWidget {
  final String? mealName;

  const _EmptyMealLogHint({required this.mealName});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Text(
        mealName == null || mealName!.isEmpty
            ? 'Sync meals for this AI day to create planned diary entries, then mark them eaten here or in Meal Plan.'
            : '$mealName is the AI target for this slot. Sync meals to create the planned diary entry before marking it eaten.',
        style: const TextStyle(
          fontFamily: 'Barlow',
          color: Colors.white60,
          fontSize: 13,
          height: 1.35,
        ),
      ),
    );
  }
}

class _FoodDetailSheet extends StatelessWidget {
  final NutritionLogEntry entry;

  const _FoodDetailSheet({required this.entry});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              entry.name,
              style: const TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 20,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'Portion ${entry.portionConsumed.toStringAsFixed(1)}x • ${entry.status}',
              style: const TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white54,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _MealMacroSummary(
              calories: entry.calories,
              protein: entry.protein,
              carbs: entry.carbs,
              fat: entry.fat,
            ),
          ],
        ),
      ),
    );
  }
}

class _AiDayMealPlansSheet extends StatefulWidget {
  final int aiPlanId;
  final AiPlanDay day;
  final VoidCallback onChanged;

  const _AiDayMealPlansSheet({
    required this.aiPlanId,
    required this.day,
    required this.onChanged,
  });

  @override
  State<_AiDayMealPlansSheet> createState() => _AiDayMealPlansSheetState();
}

class _AiDayMealPlansSheetState extends State<_AiDayMealPlansSheet> {
  bool _loading = true;
  List<NutritionMealPlan> _plans = const [];
  final Set<int> _busyPlanIds = {};

  @override
  void initState() {
    super.initState();
    _loadPlans();
  }

  Future<void> _loadPlans() async {
    setState(() => _loading = true);
    try {
      final plans = await ApiService.listMealPlans(
        pageSize: 100,
        forceRefresh: true,
      );
      if (!mounted) return;
      setState(() {
        _plans = plans
            .where(
              (plan) =>
                  plan.sourceAiPlanId == widget.aiPlanId &&
                  plan.sourceAiPlanDayNumber == widget.day.dayNumber,
            )
            .toList(growable: false);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _plans = const [];
        _loading = false;
      });
    }
  }

  Future<void> _apply(NutritionMealPlan plan) async {
    if (_busyPlanIds.contains(plan.id)) return;
    setState(() => _busyPlanIds.add(plan.id));
    try {
      await ApiService.applyMealPlan(
        mealPlanId: plan.id,
        startDate: widget.day.date,
      );
      widget.onChanged();
      await _loadPlans();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${plan.title} applied to this AI day.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback: 'Unable to apply this meal plan. Please try again.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyPlanIds.remove(plan.id));
    }
  }

  Future<void> _delete(NutritionMealPlan plan) async {
    if (_busyPlanIds.contains(plan.id)) return;
    setState(() => _busyPlanIds.add(plan.id));
    try {
      await ApiService.deleteMealPlan(plan.id);
      widget.onChanged();
      await _loadPlans();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('${plan.title} deleted.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback: 'Unable to delete this meal plan. Please try again.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyPlanIds.remove(plan.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.s14,
          AppSpacing.md,
          AppSpacing.md + bottomInset,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Meal plans for this AI day',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'Day ${widget.day.dayNumber} • apply a linked variant or remove unused ones.',
              style: const TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white54,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                child: Center(
                  child: CircularProgressIndicator(
                    color: AppColors.primary,
                    strokeWidth: 2,
                  ),
                ),
              )
            else if (_plans.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(AppRadii.lg),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: const Text(
                  'No linked meal plans yet. Tap Meals to generate one from this AI day first.',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    color: Colors.white60,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _plans.length,
                  separatorBuilder: (_, _) => Divider(
                    color: Colors.white.withValues(alpha: 0.06),
                    height: 1,
                  ),
                  itemBuilder: (context, index) {
                    final plan = _plans[index];
                    final busy = _busyPlanIds.contains(plan.id);
                    final slots = plan.items
                        .map((item) => item.mealTime)
                        .toSet()
                        .length;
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
                        '${plan.items.length} foods • $slots slots${plan.isCurrent ? ' • current' : ''}',
                        style: const TextStyle(
                          fontFamily: 'Barlow',
                          color: Colors.white54,
                        ),
                      ),
                      trailing: busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                color: Colors.white70,
                                strokeWidth: 2,
                              ),
                            )
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextButton(
                                  onPressed: () => _apply(plan),
                                  child: const Text('Apply'),
                                ),
                                IconButton(
                                  onPressed: () => _delete(plan),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: Colors.white38,
                                  ),
                                ),
                              ],
                            ),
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
  final VoidCallback? onManageMeals;

  const _QuickSyncBar({
    required this.onSyncWorkout,
    required this.onSyncMeals,
    required this.onManageMeals,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Sync this day',
            style: TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white70,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              _SyncPill(
                label: 'Workout',
                icon: Icons.fitness_center_rounded,
                onTap: onSyncWorkout,
              ),
              _SyncPill(
                label: 'Meals',
                icon: Icons.restaurant_rounded,
                onTap: onSyncMeals,
              ),
              _SyncPill(
                label: 'Plans',
                icon: Icons.layers_rounded,
                onTap: onManageMeals,
              ),
            ],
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

  String _dateLabel(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '$month/$day/${value.year}';
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xs),
      child: Text(
        title,
        style: const TextStyle(
          fontFamily: 'Barlow',
          color: Colors.white70,
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  Widget _planTile(BuildContext context, AiPlanSummary plan) {
    final archived = plan.status == 'ARCHIVED';
    final subtitleParts = [
      if (plan.primaryGoal.isNotEmpty) _goalLabel(plan.primaryGoal),
      if (plan.sessionsPerWeek > 0) '${plan.sessionsPerWeek} sessions/wk',
      if (archived && plan.archiveExpiresAt != null)
        'Saved until ${_dateLabel(plan.archiveExpiresAt!)}',
    ];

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
        subtitleParts.join(' • '),
        style: const TextStyle(fontFamily: 'Barlow', color: Colors.white54),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (archived)
            const _MetaPill(label: 'History', color: Color(0xFF9B8AFB))
          else if (plan.isRecommended)
            const _MetaPill(label: 'Recommended', color: Color(0xFF1D88FE)),
          if (plan.isCurrent) ...[
            const SizedBox(width: AppSpacing.xs),
            const _MetaPill(label: 'Current', color: AppColors.primary),
          ],
          if (!plan.isCurrent && plan.id != currentPlanId)
            const Padding(
              padding: EdgeInsets.only(left: AppSpacing.xs),
              child: Icon(Icons.chevron_right, color: Colors.white38),
            ),
        ],
      ),
      onTap: () => Navigator.of(context).pop(plan),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activePlans = plans
        .where((plan) => plan.status != 'ARCHIVED')
        .toList(growable: false);
    final archivedPlans = plans
        .where((plan) => plan.status == 'ARCHIVED')
        .toList(growable: false);
    final visiblePlans = [...activePlans, ...archivedPlans];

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
              'Active plans stay current until you switch. Archived plans are saved in Plan History for 30 days.',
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
                itemCount:
                    visiblePlans.length + (archivedPlans.isEmpty ? 1 : 2),
                separatorBuilder: (_, _) => Divider(
                  color: Colors.white.withValues(alpha: 0.06),
                  height: 1,
                ),
                itemBuilder: (context, index) {
                  if (index == 0) return _sectionTitle('Active plans');
                  final historyHeaderIndex = activePlans.length + 1;
                  if (index == historyHeaderIndex) {
                    return _sectionTitle('Plan History');
                  }
                  final planIndex = index > historyHeaderIndex
                      ? index - 2
                      : index - 1;
                  return _planTile(context, visiblePlans[planIndex]);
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
