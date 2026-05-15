import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/ai_backend_plan.dart';
import 'package:simplicity_mobile/models/nutrition.dart';
import 'package:simplicity_mobile/screens/ai_onboarding_screen.dart';
import 'package:simplicity_mobile/screens/ai_plan_screen.dart';
import 'package:simplicity_mobile/screens/workout_detail_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';

class HomeAiSummaryCard extends StatefulWidget {
  final Color cardColor;

  const HomeAiSummaryCard({super.key, required this.cardColor});

  @override
  State<HomeAiSummaryCard> createState() => _HomeAiSummaryCardState();
}

class _HomeAiSummaryCardState extends State<HomeAiSummaryCard> {
  bool _loading = false;
  AiBackendPlan? _plan;
  DailyNutritionSummary? _diary;

  @override
  void initState() {
    super.initState();
    ApiService.nutritionChanges.addListener(_onNutritionChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadPlan();
      _loadDiary();
    });
  }

  @override
  void dispose() {
    ApiService.nutritionChanges.removeListener(_onNutritionChanged);
    super.dispose();
  }

  Future<void> _loadPlan() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final plan = await ApiService.getCurrentAiPlan();
      if (!mounted) return;
      if (plan != null && plan.days.isEmpty) {
        final full = await ApiService.getAiPlanCalendar(plan.id);
        if (!mounted) return;
        setState(() {
          _plan = full;
          _loading = false;
        });
      } else {
        setState(() {
          _plan = plan;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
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

  void _onNutritionChanged() => _loadDiary();

  Future<void> _openPlan() async {
    final plan = _plan;
    if (plan != null) {
      Navigator.of(context).push(softFadeSlideRoute(AiPlanScreen(plan: plan)));
      return;
    }
    await Navigator.of(
      context,
    ).push(softFadeSlideRoute(const AiOnboardingScreen()));
    if (mounted) _loadPlan();
  }

  Future<void> _openTodayWorkout() async {
    final workouts = _todayDay?.workouts ?? const <AiPlanWorkout>[];
    if (workouts.isEmpty || workouts.first.workoutId <= 0) return;
    await Navigator.of(context).push(
      softFadeSlideRoute(
        WorkoutDetailScreen(workoutId: workouts.first.workoutId),
      ),
    );
  }

  AiPlanDay? get _todayDay {
    final days = _plan?.days ?? [];
    if (days.isEmpty) return null;
    final today = DateTime.now();
    for (final day in days) {
      if (day.date.year == today.year &&
          day.date.month == today.month &&
          day.date.day == today.day) {
        return day;
      }
    }
    return null;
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
      return _CtaCard(color: widget.cardColor, onTap: _openPlan);
    }
    return _SummaryCard(
      plan: plan,
      todayDay: _todayDay,
      diary: _diary,
      cardColor: widget.cardColor,
      ratio: _ratio,
      onTap: _openPlan,
      onWorkoutTap: _openTodayWorkout,
    );
  }
}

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
  const _CtaCard({required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return _Card(
      color: color,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'Set up your AI plan',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: AppSpacing.s6),
                Text(
                  'Personalised calories, training split, and weekly sessions.',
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
            onPressed: onTap,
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
}

// ── Summary ───────────────────────────────────────────────────────────────────

class _SummaryCard extends StatelessWidget {
  final AiBackendPlan plan;
  final AiPlanDay? todayDay;
  final DailyNutritionSummary? diary;
  final Color cardColor;
  final double Function(double, double) ratio;
  final VoidCallback onTap;
  final VoidCallback? onWorkoutTap;

  const _SummaryCard({
    required this.plan,
    required this.todayDay,
    required this.diary,
    required this.cardColor,
    required this.ratio,
    required this.onTap,
    required this.onWorkoutTap,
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
                const Icon(
                  Icons.chevron_right,
                  color: Colors.white54,
                  size: 20,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            // Today's status row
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
                _SessionsBadge(count: plan.sessionsPerWeek),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            // Calorie progress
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
            // Next action tip
            _NextMoveTip(day: today),
          ],
        ),
      ),
    );
  }

  String _todaySummaryText(AiPlanDay? day) {
    if (day == null) return plan.title.isNotEmpty ? plan.title : 'Active plan';
    if (day.isWorkoutDay && day.workouts.isNotEmpty) {
      return day.workouts.first.title;
    }
    if (day.focus.isNotEmpty) return day.focus;
    return day.isRestDay ? 'Rest and recover' : 'Light recovery day';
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

class _SessionsBadge extends StatelessWidget {
  final int count;
  const _SessionsBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.event_available_rounded,
          color: Colors.white38,
          size: 13,
        ),
        const SizedBox(width: AppSpacing.xxs),
        Text(
          '$count×/wk',
          style: const TextStyle(
            fontFamily: 'Barlow',
            color: Colors.white54,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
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
