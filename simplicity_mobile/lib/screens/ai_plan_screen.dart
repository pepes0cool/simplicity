import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/ai_backend_plan.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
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
  bool _loadingCalendar = false;
  bool _calendarFailed = false;
  int _selectedIdx = 0;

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

  Future<void> _openAdjust() async {
    final updated = await showAiAdjustSheet(context, _plan);
    if (!mounted || updated == null) return;
    setState(() {
      _plan = updated;
      _selectedIdx = 0;
    });
    if (_plan.days.isEmpty) _loadCalendar();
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
        ? _plan.days[_selectedIdx]
        : null;

    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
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
              if (selectedDay != null) AiDayDetail(day: selectedDay),
            ],
            const SizedBox(height: AppSpacing.xxl),
          ],
        ),
      ),
    );
  }
}

class _OverviewCard extends StatelessWidget {
  final AiBackendPlan plan;
  final String goalLabel;

  const _OverviewCard({required this.plan, required this.goalLabel});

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
          Row(
            children: [
              _GoalPill(label: goalLabel),
              const Spacer(),
              if (plan.sessionsPerWeek > 0)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.event_available_rounded,
                      color: Colors.white54,
                      size: 14,
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                    Text(
                      '${plan.sessionsPerWeek}×/wk',
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
            ],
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
