import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/ai_backend_plan.dart';
import 'package:simplicity_mobile/models/nutrition.dart';
import 'package:simplicity_mobile/models/subscription.dart';
import 'package:simplicity_mobile/models/workout.dart';
import 'package:simplicity_mobile/screens/ai_plan_screen.dart';
import 'package:simplicity_mobile/screens/workout_detail_screen.dart';
import 'package:simplicity_mobile/services/ai_personalization_service.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/utils/premium_access.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/widgets/personalization/personalization_suggestions_section.dart';

class HomeAiSummaryCard extends StatefulWidget {
  final Color cardColor;
  final VoidCallback? onOpenMeals;
  final VoidCallback? onOpenWorkouts;

  const HomeAiSummaryCard({
    super.key,
    required this.cardColor,
    this.onOpenMeals,
    this.onOpenWorkouts,
  });

  @override
  State<HomeAiSummaryCard> createState() => _HomeAiSummaryCardState();
}

class _HomeAiSummaryCardState extends State<HomeAiSummaryCard> {
  bool _loading = false;
  bool _creating = false;
  AiBackendPlan? _plan;
  NutritionMealPlan? _currentMealPlan;
  WorkoutSummary? _manualWorkout;
  DailyNutritionSummary? _diary;
  EntitlementsSnapshot? _entitlements;
  _WorkoutStatus _workoutStatus = _WorkoutStatus.scheduled;
  _WorkoutStatus _manualWorkoutStatus = _WorkoutStatus.scheduled;

  @override
  void initState() {
    super.initState();
    ApiService.nutritionChanges.addListener(_onNutritionChanged);
    ApiService.workoutChanges.addListener(_onWorkoutChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _refreshCard();
    });
  }

  @override
  void dispose() {
    ApiService.nutritionChanges.removeListener(_onNutritionChanged);
    ApiService.workoutChanges.removeListener(_onWorkoutChanged);
    super.dispose();
  }

  Future<void> _refreshCard({bool forceRefresh = false}) async {
    await Future.wait<void>([
      _loadPlan(forceRefresh: forceRefresh),
      _loadCurrentMealPlan(forceRefresh: forceRefresh),
      _loadDiary(),
      _loadEntitlements(forceRefresh: forceRefresh),
      _loadManualWorkout(forceRefresh: forceRefresh),
    ]);
  }

  Future<void> _loadEntitlements({bool forceRefresh = false}) async {
    try {
      final entitlements = await ApiService.getMyEntitlements(
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() => _entitlements = entitlements);
    } catch (_) {
      if (!mounted) return;
      setState(() => _entitlements = null);
    }
  }

  Future<void> _loadPlan({bool forceRefresh = false}) async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final plan = await ApiService.getCurrentAiPlan(
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      if (plan != null && plan.days.isEmpty) {
        final full = await ApiService.getAiPlanCalendar(plan.id);
        if (!mounted) return;
        setState(() {
          _plan = full;
          _loading = false;
        });
        await _loadWorkoutStatus(full);
      } else {
        setState(() {
          _plan = plan;
          _loading = false;
        });
        await _loadWorkoutStatus(plan);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _workoutStatus = _WorkoutStatus.scheduled;
      });
    }
  }

  Future<void> _loadDiary() async {
    try {
      final diary = await ApiService.getDailyNutritionDiary(
        date: DateTime.now(),
      );
      if (!mounted) return;
      setState(() => _diary = diary.summary);
    } catch (_) {
      if (mounted) setState(() => _diary = null);
    }
  }

  Future<void> _loadCurrentMealPlan({bool forceRefresh = false}) async {
    try {
      final plans = await ApiService.listMealPlans(
        pageSize: 20,
        pageNumber: 1,
        forceRefresh: forceRefresh,
      );
      NutritionMealPlan? current;
      for (final plan in plans) {
        if (plan.isCurrent) {
          current = plan;
          break;
        }
      }
      current ??= plans.isNotEmpty ? plans.first : null;
      if (!mounted) return;
      setState(() => _currentMealPlan = current);
    } catch (_) {
      if (!mounted) return;
      setState(() => _currentMealPlan = null);
    }
  }

  Future<void> _loadManualWorkout({bool forceRefresh = false}) async {
    try {
      final profile = await ApiService.fetchUserProfile(
        forceRefresh: forceRefresh,
      );
      final userId = profile?.id;
      if (userId == null) {
        if (!mounted) return;
        setState(() => _manualWorkout = null);
        return;
      }
      final workouts = await ApiService.getWorkouts(
        page: 1,
        pageSize: 24,
        isPublished: false,
        sortBy: 'newest',
      );
      WorkoutSummary? manual;
      for (final workout in workouts) {
        if (workout.createdBy == userId || workout.createdFor == userId) {
          manual = workout;
          break;
        }
      }
      manual ??= workouts.isNotEmpty ? workouts.first : null;
      if (!mounted) return;
      setState(() => _manualWorkout = manual);
      await _loadManualWorkoutStatus(manual);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _manualWorkout = null;
        _manualWorkoutStatus = _WorkoutStatus.scheduled;
      });
    }
  }

  void _onNutritionChanged() {
    _loadDiary();
    _loadCurrentMealPlan(forceRefresh: true);
  }

  void _onWorkoutChanged() => _loadManualWorkout(forceRefresh: true);

  Future<void> _openPlan() async {
    final plan = _plan;
    if (plan != null) {
      await Navigator.of(
        context,
      ).push(softFadeSlideRoute(AiPlanScreen(plan: plan)));
      if (mounted) {
        await _refreshCard(forceRefresh: true);
      }
      return;
    }
    await _createBootstrapPlan();
  }

  Future<void> _openTodayWorkout() async {
    final workouts = _todayDay?.workouts ?? const <AiPlanWorkout>[];
    final workoutId = workouts.isNotEmpty && workouts.first.workoutId > 0
        ? workouts.first.workoutId
        : _manualWorkout?.id;
    if (workoutId == null || workoutId <= 0) return;
    await Navigator.of(
      context,
    ).push(softFadeSlideRoute(WorkoutDetailScreen(workoutId: workoutId)));
    if (mounted) {
      await _refreshCard(forceRefresh: true);
    }
  }

  Future<void> _createBootstrapPlan() async {
    if (_creating) return;
    final hasAccess = await ensurePremiumFeatureAccess(
      context,
      featureKey: premiumFeatureAiPlanGeneration,
      sourceLabel: 'AI plan generation',
    );
    if (!hasAccess || !mounted) return;

    setState(() => _creating = true);
    try {
      final cached = AiPersonalizationService.cachedProfile;
      final plan = await ApiService.generateAiPlan(
        preferences: AiPlanPreferences(
          startDate: DateTime.now(),
          primaryGoal: cached?.goal,
          sessionsPerWeek: cached?.sessionsPerWeek,
          experience: cached?.experience,
          location: cached?.trainingLocation,
        ),
      );
      if (!mounted) return;
      setState(() {
        _plan = plan;
        _creating = false;
      });
      await _loadWorkoutStatus(plan);
      await _loadDiary();
      if (!mounted) return;
      await Navigator.of(
        context,
      ).push(softFadeSlideRoute(AiPlanScreen(plan: plan)));
      if (mounted) {
        await _refreshCard(forceRefresh: true);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _creating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to create your first AI week. $error')),
      );
    }
  }

  Future<void> _loadWorkoutStatus([AiBackendPlan? plan]) async {
    final today = _resolveTodayDay(plan ?? _plan);
    if (!mounted) return;
    if (today == null || !today.isWorkoutDay || today.workouts.isEmpty) {
      setState(() => _workoutStatus = _WorkoutStatus.none);
      return;
    }

    final workoutId = today.workouts.first.workoutId;
    if (workoutId <= 0) {
      setState(() => _workoutStatus = _WorkoutStatus.scheduled);
      return;
    }

    try {
      final activeSession = await ApiService.getActiveWorkoutSession();
      final history = await ApiService.getWorkoutHistory();
      if (!mounted) return;
      final now = DateTime.now();
      final isInProgress =
          activeSession.hasActiveSession &&
          activeSession.session?.workoutId == workoutId;
      final isCompleted = history.any(
        (item) => item.workoutId == workoutId && _isSameDay(item.endTime, now),
      );
      setState(() {
        _workoutStatus = isInProgress
            ? _WorkoutStatus.inProgress
            : isCompleted
            ? _WorkoutStatus.completed
            : _WorkoutStatus.scheduled;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _workoutStatus = _WorkoutStatus.scheduled);
    }
  }

  Future<void> _loadManualWorkoutStatus(WorkoutSummary? workout) async {
    if (workout == null || workout.id <= 0) {
      if (!mounted) return;
      setState(() => _manualWorkoutStatus = _WorkoutStatus.none);
      return;
    }

    try {
      final activeSession = await ApiService.getActiveWorkoutSession();
      final history = await ApiService.getWorkoutHistory();
      if (!mounted) return;
      final now = DateTime.now();
      final isInProgress =
          activeSession.hasActiveSession &&
          activeSession.session?.workoutId == workout.id;
      final isCompleted = history.any(
        (item) => item.workoutId == workout.id && _isSameDay(item.endTime, now),
      );
      setState(() {
        _manualWorkoutStatus = isInProgress
            ? _WorkoutStatus.inProgress
            : isCompleted
            ? _WorkoutStatus.completed
            : _WorkoutStatus.scheduled;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _manualWorkoutStatus = _WorkoutStatus.scheduled);
    }
  }

  AiPlanDay? get _todayDay {
    return _resolveTodayDay(_plan);
  }

  AiPlanDay? _resolveTodayDay(AiBackendPlan? plan) {
    final days = plan?.days ?? [];
    if (days.isEmpty) return null;
    final today = DateTime.now();
    for (final day in days) {
      if (_isSameDay(day.date, today)) {
        return day;
      }
    }
    return null;
  }

  bool _isSameDay(DateTime? value, DateTime other) {
    if (value == null) return false;
    final local = value.toLocal();
    return local.year == other.year &&
        local.month == other.month &&
        local.day == other.day;
  }

  double _ratio(double value, double target) {
    if (target <= 0) return 0;
    return (value / target).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return _LoadingCard(color: widget.cardColor);
    final plan = _plan;
    if (plan == null) {
      if (_manualWorkout != null || _currentMealPlan != null) {
        return _ManualPlansCard(
          cardColor: widget.cardColor,
          workout: _manualWorkout,
          mealPlan: _currentMealPlan,
          diary: _diary,
          workoutStatus: _manualWorkoutStatus,
          ratio: _ratio,
          onWorkoutTap: _manualWorkout == null
              ? widget.onOpenWorkouts
              : _openTodayWorkout,
          onMealTap: widget.onOpenMeals,
          onCreateAiTap: _createBootstrapPlan,
          hasAiAccess:
              _entitlements?.hasFeatureAccess(premiumFeatureAiPlanGeneration) ==
              true,
        );
      }
      return _CtaCard(
        color: widget.cardColor,
        onTap: _createBootstrapPlan,
        isCreating: _creating,
        hasAiAccess:
            _entitlements?.hasFeatureAccess(premiumFeatureAiPlanGeneration) ==
            true,
        onOpenMeals: widget.onOpenMeals,
        onOpenWorkouts: widget.onOpenWorkouts,
      );
    }
    return _SummaryCard(
      plan: plan,
      currentMealPlan: _currentMealPlan,
      todayDay: _todayDay,
      diary: _diary,
      workoutStatus: _workoutStatus,
      cardColor: widget.cardColor,
      ratio: _ratio,
      onTap: _openPlan,
      onWorkoutTap: _openTodayWorkout,
      onMealTap: widget.onOpenMeals,
    );
  }
}

enum _WorkoutStatus { none, scheduled, inProgress, completed }

// ── Loading ──────────────────────────────────────────────────────────────────

class _LoadingCard extends StatelessWidget {
  final Color color;
  const _LoadingCard({required this.color});

  @override
  Widget build(BuildContext context) {
    return _Card(
      color: color,
      child: Row(
        children: const [
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
            ),
          ),
          SizedBox(width: AppSpacing.sm),
          Text(
            'Loading AI plan…',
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
}

// ── CTA ──────────────────────────────────────────────────────────────────────

class _CtaCard extends StatelessWidget {
  final Color color;
  final VoidCallback onTap;
  final bool isCreating;
  final bool hasAiAccess;
  final VoidCallback? onOpenMeals;
  final VoidCallback? onOpenWorkouts;

  const _CtaCard({
    required this.color,
    required this.onTap,
    required this.isCreating,
    required this.hasAiAccess,
    this.onOpenMeals,
    this.onOpenWorkouts,
  });

  @override
  Widget build(BuildContext context) {
    if (!hasAiAccess) {
      return _Card(
        color: color,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Manual plans stay available',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: AppSpacing.s6),
            const Text(
              'AI week generation needs Plus, but you can still build workout and meal plans manually.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white70,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                if (onOpenWorkouts != null)
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadii.md),
                        ),
                      ),
                      onPressed: onOpenWorkouts,
                      child: const Text(
                        'Build workout',
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                if (onOpenWorkouts != null && onOpenMeals != null)
                  const SizedBox(width: AppSpacing.xs),
                if (onOpenMeals != null)
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.18),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadii.md),
                        ),
                      ),
                      onPressed: onOpenMeals,
                      child: const Text(
                        'Meal plans',
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: onTap,
                child: const Text('Unlock AI plan'),
              ),
            ),
          ],
        ),
      );
    }

    return _Card(
      color: color,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'Create your first AI week',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: AppSpacing.s6),
                Text(
                  'Generate a 7-day workout, recovery, and nutrition structure from your profile.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.md),
              ),
            ),
            onPressed: isCreating ? null : onTap,
            child: isCreating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text(
                    'Create plan',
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
}

// ── Manual Plans ─────────────────────────────────────────────────────────────

class _ManualPlansCard extends StatelessWidget {
  final Color cardColor;
  final WorkoutSummary? workout;
  final NutritionMealPlan? mealPlan;
  final DailyNutritionSummary? diary;
  final _WorkoutStatus workoutStatus;
  final double Function(double, double) ratio;
  final VoidCallback? onWorkoutTap;
  final VoidCallback? onMealTap;
  final VoidCallback onCreateAiTap;
  final bool hasAiAccess;

  const _ManualPlansCard({
    required this.cardColor,
    required this.workout,
    required this.mealPlan,
    required this.diary,
    required this.workoutStatus,
    required this.ratio,
    required this.onWorkoutTap,
    required this.onMealTap,
    required this.onCreateAiTap,
    required this.hasAiAccess,
  });

  Color _workoutStatusColor() {
    switch (workoutStatus) {
      case _WorkoutStatus.completed:
        return const Color(0xFF05C168);
      case _WorkoutStatus.inProgress:
        return const Color(0xFFFFC857);
      case _WorkoutStatus.scheduled:
        return Colors.white54;
      case _WorkoutStatus.none:
        return Colors.white38;
    }
  }

  String _workoutStatusLabel() {
    switch (workoutStatus) {
      case _WorkoutStatus.completed:
        return 'Completed';
      case _WorkoutStatus.inProgress:
        return 'In progress';
      case _WorkoutStatus.scheduled:
        return 'Scheduled';
      case _WorkoutStatus.none:
        return 'Workout';
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeWorkout = workout;
    final activeMealPlan = mealPlan;

    final calTarget = activeMealPlan?.totalCalories?.toDouble() ?? 0.0;
    final consumed = diary?.netCalories ?? diary?.caloriesConsumed ?? 0;

    // Estimate protein target if not provided by meal plan
    final proTarget = calTarget > 0 ? (calTarget * 0.3) / 4.0 : 0.0;
    final consumedPro = diary?.proteinConsumed ?? 0;

    return _Card(
      color: cardColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: const Icon(
                  Icons.assignment_turned_in_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Manual Plan Active',
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Your daily structure',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (activeWorkout != null) ...[
            Row(
              children: [
                _StatusBadge(label: 'Workout', color: AppColors.primary),
                const SizedBox(width: AppSpacing.s10),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onWorkoutTap,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            activeWorkout.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Barlow',
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xxs),
                        const Icon(
                          Icons.open_in_new_rounded,
                          color: Colors.white38,
                          size: 13,
                        ),
                      ],
                    ),
                  ),
                ),
                _StatusBadge(
                  label: _workoutStatusLabel(),
                  color: _workoutStatusColor(),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s10),
          ],
          if (activeMealPlan != null) ...[
            Text(
              'Current Meal Plan: ${activeMealPlan.title}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (calTarget > 0) ...[
            _ProgressRow(
              label: 'Calories',
              value: '${consumed.round()} / ${calTarget.round()} kcal',
              progress: ratio(consumed, calTarget),
              color: AppColors.primary,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (proTarget > 0) ...[
            _ProgressRow(
              label: 'Protein (Est.)',
              value: '${consumedPro.round()}g / ${proTarget.round()}g',
              progress: ratio(consumedPro, proTarget),
              color: const Color(0xFF05C168),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          _ActionRow(
            showWorkoutAction: true,
            canOpenWorkout: activeWorkout != null || onWorkoutTap != null,
            onWorkoutTap: onWorkoutTap,
            onMealTap: onMealTap,
          ),
          if (hasAiAccess) ...[
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: onCreateAiTap,
                child: const Text('Unlock AI plan'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Summary ───────────────────────────────────────────────────────────────────

class _SummaryCard extends StatelessWidget {
  final AiBackendPlan plan;
  final NutritionMealPlan? currentMealPlan;
  final AiPlanDay? todayDay;
  final DailyNutritionSummary? diary;
  final _WorkoutStatus workoutStatus;
  final Color cardColor;
  final double Function(double, double) ratio;
  final VoidCallback onTap;
  final VoidCallback? onWorkoutTap;
  final VoidCallback? onMealTap;

  const _SummaryCard({
    required this.plan,
    required this.currentMealPlan,
    required this.todayDay,
    required this.diary,
    required this.workoutStatus,
    required this.cardColor,
    required this.ratio,
    required this.onTap,
    required this.onWorkoutTap,
    required this.onMealTap,
  });

  Color _typeColor(String type) {
    switch (type) {
      case 'WORKOUT':
        return AppColors.primary;
      case 'RECOVERY':
        return const Color(0xFF1D88FE);
      default:
        return Colors.white38;
    }
  }

  String _typeLabel(String type) {
    switch (type) {
      case 'WORKOUT':
        return 'Workout';
      case 'RECOVERY':
        return 'Recovery';
      default:
        return 'Rest day';
    }
  }

  Color _workoutStatusColor() {
    switch (workoutStatus) {
      case _WorkoutStatus.completed:
        return const Color(0xFF05C168);
      case _WorkoutStatus.inProgress:
        return const Color(0xFFFFC857);
      case _WorkoutStatus.scheduled:
        return Colors.white54;
      case _WorkoutStatus.none:
        return Colors.white38;
    }
  }

  String _workoutStatusLabel(AiPlanDay? today) {
    if (today == null) return 'Today';
    if (!today.isWorkoutDay) {
      return today.isRestDay ? 'Rest day' : 'Recovery day';
    }
    switch (workoutStatus) {
      case _WorkoutStatus.completed:
        return 'Completed';
      case _WorkoutStatus.inProgress:
        return 'In progress';
      case _WorkoutStatus.scheduled:
        return 'Scheduled';
      case _WorkoutStatus.none:
        return 'Workout day';
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = todayDay;
    final dt = today?.targets ?? plan.dailyTargets;
    final calTarget = dt.calories.toDouble();
    final proTarget = dt.proteinG;
    final consumed = diary?.caloriesConsumed ?? 0;
    final consumedPro = diary?.proteinConsumed ?? 0;
    final activeWorkout =
        today?.isWorkoutDay == true && today!.workouts.isNotEmpty
        ? today.workouts.first
        : null;
    final canOpenWorkout = activeWorkout != null && activeWorkout.workoutId > 0;
    final calorieDelta = consumed - calTarget;
    final proteinDelta = consumedPro - proTarget;
    final warning = _warningText(
      caloriesDelta: calorieDelta,
      proteinDelta: proteinDelta,
      hasMeaningfulDiary: consumed > 0 || consumedPro > 0,
    );

    return GestureDetector(
      onTap: onTap,
      child: _Card(
        color: cardColor,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(AppRadii.md),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'AI Coach',
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        'Today at a glance',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          color: Colors.white54,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (plan.isRecommended)
                  const Padding(
                    padding: EdgeInsets.only(right: AppSpacing.xs),
                    child: _StatusBadge(
                      label: 'Recommended',
                      color: Color(0xFF1D88FE),
                    ),
                  ),
                const Icon(
                  Icons.chevron_right,
                  color: Colors.white54,
                  size: 20,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            const PersonalizationSuggestionsSection(
              featuredOnHome: true,
              maxPending: 1,
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                if (today != null)
                  _StatusBadge(
                    label: _typeLabel(today.dayType),
                    color: _typeColor(today.dayType),
                  ),
                const SizedBox(width: AppSpacing.s10),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: canOpenWorkout ? onWorkoutTap : null,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _todaySummaryText(today),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Barlow',
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        if (canOpenWorkout) ...[
                          const SizedBox(width: AppSpacing.xxs),
                          const Icon(
                            Icons.open_in_new_rounded,
                            color: Colors.white38,
                            size: 13,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                _StatusBadge(
                  label: _workoutStatusLabel(today),
                  color: _workoutStatusColor(),
                ),
              ],
            ),
            if (today != null) ...[
              const SizedBox(height: AppSpacing.s10),
              Text(
                _balanceText(
                  today: today,
                  caloriesDelta: calorieDelta,
                  proteinDelta: proteinDelta,
                ),
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (currentMealPlan != null) ...[
              const SizedBox(height: AppSpacing.s10),
              Text(
                _mealPlanLine(currentMealPlan!),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            if (calTarget > 0)
              _ProgressRow(
                label: 'Calories',
                value: '${consumed.round()} / ${calTarget.round()} kcal',
                progress: ratio(consumed, calTarget),
                color: AppColors.primary,
              ),
            if (calTarget > 0) const SizedBox(height: AppSpacing.sm),
            // Protein progress
            if (proTarget > 0)
              _ProgressRow(
                label: 'Protein',
                value: '${consumedPro.round()}g / ${proTarget.round()}g',
                progress: ratio(consumedPro, proTarget),
                color: const Color(0xFF05C168),
              ),
            if (proTarget > 0) const SizedBox(height: AppSpacing.sm),
            if (warning != null) ...[
              _WarningBanner(text: warning),
              const SizedBox(height: AppSpacing.sm),
            ],
            _ActionRow(
              showWorkoutAction: today?.isWorkoutDay == true,
              canOpenWorkout: canOpenWorkout,
              onWorkoutTap: onWorkoutTap,
              onMealTap: onMealTap,
            ),
            const SizedBox(height: AppSpacing.sm),
            _NextMoveTip(day: today),
          ],
        ),
      ),
    );
  }

  String _balanceText({
    required AiPlanDay today,
    required double caloriesDelta,
    required double proteinDelta,
  }) {
    if (today.isRestDay) {
      return 'Today is built for rest. Keep calories and protein tracking steady.';
    }
    if (today.isRecoveryDay) {
      return 'Recovery still counts. Keep food logging aligned with the day targets.';
    }

    final calorieLine = caloriesDelta >= 0
        ? '${caloriesDelta.round()} kcal over target'
        : '${caloriesDelta.abs().round()} kcal left';
    final proteinLine = proteinDelta >= 0
        ? '${proteinDelta.round()}g protein over target'
        : '${proteinDelta.abs().round()}g protein left';
    return '$calorieLine • $proteinLine';
  }

  String? _warningText({
    required double caloriesDelta,
    required double proteinDelta,
    required bool hasMeaningfulDiary,
  }) {
    if (!hasMeaningfulDiary) return null;
    final hour = DateTime.now().hour;
    if (caloriesDelta >= 250) {
      return 'You are meaningfully above today\'s calorie target. A lighter next meal can smooth the day out.';
    }
    if (hour >= 18 && proteinDelta <= -30) {
      return 'Protein is still well below today\'s target. A lean meal or shake can help close the gap tonight.';
    }
    return null;
  }

  String _todaySummaryText(AiPlanDay? day) {
    if (day == null) return plan.title.isNotEmpty ? plan.title : 'Active plan';
    if (day.isWorkoutDay && day.workouts.isNotEmpty) {
      return day.workouts.first.title;
    }
    if (day.focus.isNotEmpty) return day.focus;
    return day.isRestDay ? 'Rest and recover' : 'Light recovery day';
  }

  String _mealPlanLine(NutritionMealPlan mealPlan) {
    final parts = <String>[
      'Meal plan: ${mealPlan.title}',
      if (mealPlan.isCurrent) 'Current',
      if (mealPlan.isRecommended) 'Recommended',
    ];
    return parts.join(' • ');
  }
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _StatusBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.s3,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadii.xs),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Barlow',
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ProgressRow extends StatelessWidget {
  final String label;
  final String value;
  final double progress;
  final Color color;

  const _ProgressRow({
    required this.label,
    required this.value,
    required this.progress,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              value,
              style: const TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white54,
                fontSize: 12,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.r3),
          child: LinearProgressIndicator(
            minHeight: 5,
            value: progress,
            backgroundColor: Colors.white.withValues(alpha: 0.10),
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}

class _WarningBanner extends StatelessWidget {
  final String text;

  const _WarningBanner({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: const Color(0x26FFC857),
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: const Color(0x55FFC857)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: Color(0xFFFFC857),
            size: 16,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final bool showWorkoutAction;
  final bool canOpenWorkout;
  final VoidCallback? onWorkoutTap;
  final VoidCallback? onMealTap;

  const _ActionRow({
    required this.showWorkoutAction,
    required this.canOpenWorkout,
    required this.onWorkoutTap,
    required this.onMealTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (showWorkoutAction)
          Expanded(
            child: _ActionButton(
              label: canOpenWorkout ? 'Open workout' : 'Workout planned',
              icon: Icons.fitness_center_rounded,
              onTap: canOpenWorkout ? onWorkoutTap : null,
              filled: true,
            ),
          ),
        if (showWorkoutAction && onMealTap != null)
          const SizedBox(width: AppSpacing.xs),
        if (onMealTap != null)
          Expanded(
            child: _ActionButton(
              label: 'Open food log',
              icon: Icons.restaurant_menu_rounded,
              onTap: onMealTap,
              filled: false,
            ),
          ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool filled;

  const _ActionButton({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.filled,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.md),
      child: Ink(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.s10,
        ),
        decoration: BoxDecoration(
          color: filled
              ? AppColors.primary.withValues(alpha: onTap == null ? 0.08 : 0.16)
              : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(
            color: filled
                ? AppColors.primary.withValues(
                    alpha: onTap == null ? 0.16 : 0.35,
                  )
                : Colors.white.withValues(alpha: 0.10),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: onTap == null ? Colors.white38 : Colors.white,
            ),
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Barlow',
                  color: onTap == null ? Colors.white38 : Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NextMoveTip extends StatelessWidget {
  final AiPlanDay? day;
  const _NextMoveTip({required this.day});

  String get _label {
    final d = day;
    if (d == null) return 'Open plan';
    if (d.isWorkoutDay && d.workouts.isNotEmpty) return 'Start workout';
    if (d.meals.isNotEmpty) return 'Log meal';
    return 'Review targets';
  }

  String get _tip {
    final d = day;
    if (d == null) return 'Tap to view your full plan.';
    if (d.isWorkoutDay && d.workouts.isNotEmpty) {
      final w = d.workouts.first;
      return '${w.durationMin} min · ${w.category.isNotEmpty ? w.category : 'session'} scheduled';
    }
    if (d.meals.isNotEmpty) {
      return 'Next: ${_mealLabel(d.meals.first.mealTime)} · ${d.meals.first.targetCalories} kcal';
    }
    return d.notes.isNotEmpty
        ? d.notes
        : 'Stay on track with your nutrition targets.';
  }

  String _mealLabel(String t) {
    switch (t.toUpperCase()) {
      case 'BREAKFAST':
        return 'Breakfast';
      case 'LUNCH':
        return 'Lunch';
      case 'DINNER':
        return 'Dinner';
      case 'SNACK':
        return 'Snack';
      default:
        return t;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(AppRadii.sm),
            ),
            child: const Icon(
              Icons.arrow_forward_rounded,
              color: AppColors.primary,
              size: 16,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  _tip,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Shared card shell ─────────────────────────────────────────────────────────

class _Card extends StatelessWidget {
  final Color color;
  final Widget child;

  const _Card({required this.color, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppRadii.r16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.32),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}
