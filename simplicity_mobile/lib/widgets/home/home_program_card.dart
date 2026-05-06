import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/workout.dart';
import 'package:simplicity_mobile/models/workout_session.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/widgets/home/home_design.dart';

class HomeProgramCard extends StatefulWidget {
  final Color cardColor;

  const HomeProgramCard({super.key, required this.cardColor});

  @override
  State<HomeProgramCard> createState() => _HomeProgramCardState();
}

class _HomeProgramCardState extends State<HomeProgramCard> {
  late Future<_ProgramSnapshot> _snapshotFuture;

  @override
  void initState() {
    super.initState();
    _snapshotFuture = _loadSnapshot();
  }

  Future<_ProgramSnapshot> _loadSnapshot() async {
    final results = await Future.wait<Object>([
      ApiService.getActiveWorkoutSession(),
      ApiService.getWorkoutHistory(),
      ApiService.getWorkouts(page: 1, pageSize: 50, isPublished: true),
    ]);

    return _ProgramSnapshot.fromData(
      activeSession: results[0] as WorkoutActiveSession,
      history: results[1] as List<WorkoutHistoryItem>,
      workouts: results[2] as List<WorkoutSummary>,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_ProgramSnapshot>(
      future: _snapshotFuture,
      builder: (context, snapshot) {
        final data = snapshot.data ?? _ProgramSnapshot.empty();
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final isCompact = width < 360;
            final metrics = data.metrics(isCompact: isCompact);

            return Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: widget.cardColor,
                borderRadius: BorderRadius.circular(AppRadii.r15),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Training progress',
                          style: homeTextStyle(
                            size: 16,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const _PassivePill(
                        icon: Icons.calendar_today_rounded,
                        label: 'This month',
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _StatusPanel(data: data),
                  const SizedBox(height: AppSpacing.md),
                  _ProgressStrip(
                    progress: data.monthProgress,
                    label: data.progressLabel,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      for (var i = 0; i < metrics.length; i++) ...[
                        Expanded(child: _MetricTile(metric: metrics[i])),
                        if (i != metrics.length - 1)
                          SizedBox(width: isCompact ? 8 : 10),
                      ],
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _StatusPanel extends StatelessWidget {
  final _ProgramSnapshot data;

  const _StatusPanel({required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1F),
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: const Color(0xFF2D2D31)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: data.hasActiveSession
                  ? const Color(0x331D88FE)
                  : const Color(0x33FF5A65),
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: Icon(
              data.hasActiveSession
                  ? Icons.play_arrow_rounded
                  : Icons.fitness_center_rounded,
              color: data.hasActiveSession
                  ? const Color(0xFF1D88FE)
                  : const Color(0xFFFF5A65),
              size: 24,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.eyebrow,
                  style: homeTextStyle(size: 12, color: homeMutedTextColor),
                ),
                const SizedBox(height: AppSpacing.s3),
                Text(
                  data.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: homeTextStyle(size: 14, weight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressStrip extends StatelessWidget {
  final double progress;
  final String label;

  const _ProgressStrip({required this.progress, required this.label});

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
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: homeTextStyle(size: 13, color: homeMutedTextColor),
              ),
            ),
            Text(
              '${(progress * 100).round()}%',
              style: homeTextStyle(size: 13, weight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.r3),
          child: LinearProgressIndicator(
            minHeight: 7,
            value: progress.clamp(0.0, 1.0),
            backgroundColor: const Color(0xFF303034),
            valueColor: const AlwaysStoppedAnimation(Color(0xFFFF5A65)),
          ),
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  final _ProgramMetric metric;

  const _MetricTile({required this.metric});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 96),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s10,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1F),
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: const Color(0xFF2D2D31)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(metric.icon, color: metric.color, size: 17),
          const SizedBox(height: AppSpacing.s10),
          Text(
            metric.valueText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: homeTextStyle(
              size: 13,
              weight: FontWeight.w800,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            metric.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: homeTextStyle(
              size: 10,
              color: homeMutedTextColor,
              height: 1.1,
            ),
          ),
          const SizedBox(height: AppSpacing.s6),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.r3),
            child: LinearProgressIndicator(
              minHeight: 3,
              value: metric.progress,
              backgroundColor: const Color(0xFF303034),
              valueColor: AlwaysStoppedAnimation(metric.color),
            ),
          ),
        ],
      ),
    );
  }
}

class _PassivePill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _PassivePill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      decoration: BoxDecoration(
        color: const Color(0xFF242427),
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: const Color(0xFF343438)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: homeMutedTextColor, size: 14),
          const SizedBox(width: AppSpacing.xs),
          Text(
            label,
            style: homeTextStyle(size: 12, color: homeMutedTextColor),
          ),
        ],
      ),
    );
  }
}

class _ProgramSnapshot {
  final bool hasActiveSession;
  final String? activeTitle;
  final int activeProgramCount;
  final int sessionsThisMonth;
  final int caloriesThisMonth;
  final int minutesThisMonth;
  final int availablePrograms;

  const _ProgramSnapshot({
    required this.hasActiveSession,
    required this.activeTitle,
    required this.activeProgramCount,
    required this.sessionsThisMonth,
    required this.caloriesThisMonth,
    required this.minutesThisMonth,
    required this.availablePrograms,
  });

  factory _ProgramSnapshot.empty() {
    return const _ProgramSnapshot(
      hasActiveSession: false,
      activeTitle: null,
      activeProgramCount: 0,
      sessionsThisMonth: 0,
      caloriesThisMonth: 0,
      minutesThisMonth: 0,
      availablePrograms: 0,
    );
  }

  factory _ProgramSnapshot.fromData({
    required WorkoutActiveSession activeSession,
    required List<WorkoutHistoryItem> history,
    required List<WorkoutSummary> workouts,
  }) {
    final now = DateTime.now();
    final monthHistory = history
        .where((item) {
          final started = item.startTime;
          return started != null &&
              started.year == now.year &&
              started.month == now.month;
        })
        .toList(growable: false);
    final activeTitles = <String>{};
    if (activeSession.hasActiveSession && activeSession.session != null) {
      final title = activeSession.session!.workoutTitle.trim();
      if (title.isNotEmpty) activeTitles.add(title.toLowerCase());
    }
    for (final item in monthHistory) {
      final title = item.title.trim();
      if (title.isNotEmpty) activeTitles.add(title.toLowerCase());
      if (activeTitles.length >= 3) break;
    }

    return _ProgramSnapshot(
      hasActiveSession: activeSession.hasActiveSession,
      activeTitle: activeSession.session?.workoutTitle,
      activeProgramCount: activeTitles.length,
      sessionsThisMonth: monthHistory.length,
      caloriesThisMonth: monthHistory.fold<int>(
        0,
        (sum, item) => sum + item.totalCaloriesBurned.round(),
      ),
      minutesThisMonth: monthHistory.fold<int>(
        0,
        (sum, item) => sum + _durationMinutes(item),
      ),
      availablePrograms: workouts.length,
    );
  }

  String get eyebrow => hasActiveSession ? 'Current session' : 'This month';

  double get monthProgress => _progress(sessionsThisMonth, 12);

  String get progressLabel {
    if (sessionsThisMonth == 0) return 'No completed sessions this month';
    return '$sessionsThisMonth of 12 monthly sessions';
  }

  String get title {
    final cleanActiveTitle = activeTitle?.trim();
    if (hasActiveSession &&
        cleanActiveTitle != null &&
        cleanActiveTitle.isNotEmpty) {
      return cleanActiveTitle;
    }
    if (activeProgramCount > 0) {
      final noun = activeProgramCount == 1 ? 'program' : 'programs';
      return '$activeProgramCount active $noun';
    }
    if (availablePrograms > 0) {
      return '$availablePrograms programs available';
    }
    return 'No active program yet';
  }

  List<_ProgramMetric> metrics({required bool isCompact}) {
    return [
      _ProgramMetric(
        color: const Color(0xFF1D88FE),
        icon: Icons.local_fire_department_rounded,
        progress: _progress(sessionsThisMonth, 12),
        valueText: '$sessionsThisMonth',
        label: 'Sessions',
      ),
      _ProgramMetric(
        color: const Color(0xFFFF5A65),
        icon: Icons.bolt_rounded,
        progress: _progress(caloriesThisMonth, 2000),
        valueText: _compactNumber(caloriesThisMonth),
        label: isCompact ? 'Kcal' : 'Kcal burned',
      ),
      _ProgramMetric(
        color: const Color(0xFF05C168),
        icon: Icons.timer_rounded,
        progress: _progress(minutesThisMonth, 720),
        valueText: '$minutesThisMonth min',
        label: isCompact ? 'Minutes' : 'Workout',
      ),
    ];
  }

  static int _durationMinutes(WorkoutHistoryItem item) {
    final started = item.startTime;
    final ended = item.endTime;
    if (started == null || ended == null || ended.isBefore(started)) return 0;
    return ended.difference(started).inMinutes;
  }

  static double _progress(num value, num goal) {
    if (goal <= 0) return 0;
    return (value / goal).clamp(0.0, 1.0).toDouble();
  }

  static String _compactNumber(int value) {
    if (value >= 1000) {
      final compact = value / 1000;
      return '${compact.toStringAsFixed(compact >= 10 ? 0 : 1)}k';
    }
    return '$value';
  }
}

class _ProgramMetric {
  final Color color;
  final IconData icon;
  final double progress;
  final String valueText;
  final String label;

  const _ProgramMetric({
    required this.color,
    required this.icon,
    required this.progress,
    required this.valueText,
    required this.label,
  });
}
