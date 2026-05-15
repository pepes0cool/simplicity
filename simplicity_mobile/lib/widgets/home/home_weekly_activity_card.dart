import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/workout_session.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/widgets/home/home_design.dart';

class HomeWeeklyActivityCard extends StatefulWidget {
  final Color cardColor;

  const HomeWeeklyActivityCard({super.key, required this.cardColor});

  @override
  State<HomeWeeklyActivityCard> createState() => _HomeWeeklyActivityCardState();
}

class _HomeWeeklyActivityCardState extends State<HomeWeeklyActivityCard> {
  late Future<_WeekSnapshot> _snapshotFuture;

  @override
  void initState() {
    super.initState();
    _snapshotFuture = _loadSnapshot();
  }

  Future<_WeekSnapshot> _loadSnapshot() async {
    final history = await ApiService.getWorkoutHistory();
    return _WeekSnapshot.fromHistory(history);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_WeekSnapshot>(
      future: _snapshotFuture,
      builder: (context, snapshot) {
        final data = snapshot.data ?? _WeekSnapshot.empty();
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
                      'Weekly activity',
                      style: homeTextStyle(size: 16, weight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    data.streakLabel,
                    style: homeTextStyle(size: 12, color: homeMutedTextColor),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                data.rangeLabel,
                style: homeTextStyle(size: 12, color: homeMutedTextColor),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: data.days
                    .map(
                      (day) => Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: _ActivityDay(day: day),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: AppSpacing.md),
              const Divider(color: homeDividerColor, thickness: 1, height: 1),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: _WeekFact(
                      label: 'Sessions',
                      value: '${data.sessions}',
                      color: const Color(0xFF1D88FE),
                    ),
                  ),
                  Expanded(
                    child: _WeekFact(
                      label: 'Kcal',
                      value: '${data.calories}',
                      color: const Color(0xFFFF5A65),
                    ),
                  ),
                  Expanded(
                    child: _WeekFact(
                      label: 'Minutes',
                      value: '${data.minutes}',
                      color: const Color(0xFF05C168),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ActivityDay extends StatelessWidget {
  final _WeekDaySnapshot day;

  const _ActivityDay({required this.day});

  @override
  Widget build(BuildContext context) {
    final height = 24.0 + (day.intensity * 42.0);
    final color = day.hasWorkout
        ? const Color(0xFFFF5A65)
        : const Color(0xFF303034);
    return Column(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(
              color: day.isToday ? Colors.white : const Color(0xFF3A3A3F),
              width: day.isToday ? 1.2 : 1,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          day.label,
          style: homeTextStyle(
            size: 12,
            weight: day.isToday ? FontWeight.w700 : FontWeight.w400,
            color: day.isToday ? Colors.white : homeMutedTextColor,
          ),
        ),
      ],
    );
  }
}

class _WeekFact extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _WeekFact({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: Text(
            '$value $label',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: homeTextStyle(size: 12, color: homeMutedTextColor),
          ),
        ),
      ],
    );
  }
}

class _WeekSnapshot {
  final List<_WeekDaySnapshot> days;
  final int sessions;
  final int calories;
  final int minutes;
  final int streakDays;
  final String rangeLabel;

  const _WeekSnapshot({
    required this.days,
    required this.sessions,
    required this.calories,
    required this.minutes,
    required this.streakDays,
    required this.rangeLabel,
  });

  factory _WeekSnapshot.empty() {
    final now = DateTime.now();
    final start = _startOfWeek(now);
    return _WeekSnapshot(
      days: _buildDays(start, const []),
      sessions: 0,
      calories: 0,
      minutes: 0,
      streakDays: 0,
      rangeLabel: _rangeLabel(start),
    );
  }

  factory _WeekSnapshot.fromHistory(List<WorkoutHistoryItem> history) {
    final now = DateTime.now();
    final start = _startOfWeek(now);
    final end = start.add(const Duration(days: 7));
    final weekHistory = history
        .where((item) {
          final started = item.startTime;
          return started != null &&
              !started.isBefore(start) &&
              started.isBefore(end);
        })
        .toList(growable: false);

    return _WeekSnapshot(
      days: _buildDays(start, weekHistory),
      sessions: weekHistory.length,
      calories: weekHistory.fold<int>(
        0,
        (sum, item) => sum + item.totalCaloriesBurned.round(),
      ),
      minutes: weekHistory.fold<int>(
        0,
        (sum, item) => sum + _durationMinutes(item),
      ),
      streakDays: _streakDays(history),
      rangeLabel: _rangeLabel(start),
    );
  }

  String get streakLabel {
    if (streakDays <= 0) return 'Start streak';
    return '$streakDays day streak';
  }

  static List<_WeekDaySnapshot> _buildDays(
    DateTime start,
    List<WorkoutHistoryItem> history,
  ) {
    final now = DateTime.now();
    final labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final counts = List<int>.filled(7, 0);
    for (final item in history) {
      final started = item.startTime;
      if (started == null) continue;
      final index = started.difference(start).inDays;
      if (index >= 0 && index < counts.length) counts[index]++;
    }
    final maxCount = counts.fold<int>(
      1,
      (max, count) => count > max ? count : max,
    );
    return List.generate(7, (index) {
      final day = start.add(Duration(days: index));
      final count = counts[index];
      return _WeekDaySnapshot(
        label: labels[index],
        hasWorkout: count > 0,
        isToday:
            day.year == now.year &&
            day.month == now.month &&
            day.day == now.day,
        intensity: count == 0 ? 0 : (count / maxCount).clamp(0.25, 1.0),
      );
    });
  }

  static DateTime _startOfWeek(DateTime value) {
    final local = DateTime(value.year, value.month, value.day);
    return local.subtract(Duration(days: local.weekday - DateTime.monday));
  }

  static String _rangeLabel(DateTime start) {
    final end = start.add(const Duration(days: 6));
    return '${start.day}/${start.month} - ${end.day}/${end.month}';
  }

  static int _streakDays(List<WorkoutHistoryItem> history) {
    final workoutDays = <DateTime>{};
    for (final item in history) {
      final started = item.startTime;
      if (started == null) continue;
      workoutDays.add(DateTime(started.year, started.month, started.day));
    }
    final today = DateTime.now();
    var cursor = DateTime(today.year, today.month, today.day);
    var streak = 0;
    while (workoutDays.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  static int _durationMinutes(WorkoutHistoryItem item) {
    final started = item.startTime;
    final ended = item.endTime;
    if (started == null || ended == null || ended.isBefore(started)) return 0;
    return ended.difference(started).inMinutes;
  }
}

class _WeekDaySnapshot {
  final String label;
  final bool hasWorkout;
  final bool isToday;
  final double intensity;

  const _WeekDaySnapshot({
    required this.label,
    required this.hasWorkout,
    required this.isToday,
    required this.intensity,
  });
}
