import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/exercise.dart';
import 'package:simplicity_mobile/screens/dashboard_screen.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/widgets/app_bottom_nav.dart';
import 'package:simplicity_mobile/widgets/workout/exercise_list_tile.dart';

class WorkoutSummaryItem {
  final ExerciseSummary exercise;
  final int sets;
  final int reps;

  const WorkoutSummaryItem({
    required this.exercise,
    required this.sets,
    required this.reps,
  });
}

class WorkoutSummaryScreen extends StatelessWidget {
  final Duration workoutTime;
  final DateTime completedAt;
  final List<WorkoutSummaryItem> items;

  const WorkoutSummaryScreen({
    super.key,
    required this.workoutTime,
    required this.completedAt,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111315),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF1A1C20),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
              child: Column(
                children: [
                  const Text(
                    'NICE WORKOUT!',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 18),
                  _WorkoutDonut(itemCount: items.length),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _SummaryMeta(
                          label: 'Workout time',
                          value: _formatDuration(workoutTime),
                        ),
                      ),
                      Container(width: 1, height: 34, color: Colors.white24),
                      Expanded(
                        child: _SummaryMeta(
                          label: 'Date',
                          value: _formatDate(completedAt),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Expanded(
                    child: ListView.separated(
                      physics: const BouncingScrollPhysics(),
                      itemCount: items.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        return Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF232529),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(10),
                                child: ExerciseListTile(
                                  exercise: item.exercise,
                                  subtitle: item.exercise.category ?? 'Core',
                                  durationLabel: '6 min',
                                  trailing: const SizedBox.shrink(),
                                  onTap: () {},
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 10,
                                ),
                                decoration: const BoxDecoration(
                                  color: Color(0xFF35363A),
                                  borderRadius: BorderRadius.vertical(
                                    bottom: Radius.circular(14),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${item.sets} set',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontFamily: 'Barlow',
                                          fontSize: 13,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      width: 1,
                                      height: 18,
                                      color: Colors.white24,
                                    ),
                                    Expanded(
                                      child: Text(
                                        '${item.reps} rep',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontFamily: 'Barlow',
                                          fontSize: 13,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        Navigator.of(context).pushAndRemoveUntil(
                          softFadeSlideRoute(
                            const DashboardScreen(initialIndex: 1),
                          ),
                          (route) => false,
                        );
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFDD0426),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Done',
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: 1,
        onChanged: (index) {
          Navigator.of(context).pushAndRemoveUntil(
            softFadeSlideRoute(DashboardScreen(initialIndex: index)),
            (route) => false,
          );
        },
      ),
    );
  }

  static String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  static String _formatDate(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    final year = value.year.toString();
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '$month/$day/$year $hour:$minute';
  }
}

class _SummaryMeta extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryMeta({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 13,
            color: Colors.white70,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}

class _WorkoutDonut extends StatelessWidget {
  final int itemCount;

  const _WorkoutDonut({required this.itemCount});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 190,
      height: 190,
      child: CustomPaint(
        painter: _WorkoutDonutPainter(),
        child: Center(
          child: Container(
            width: 58,
            height: 58,
            decoration: const BoxDecoration(
              color: Color(0xFF111315),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              '$itemCount',
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WorkoutDonutPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 46.0;
    final center = size.center(Offset.zero);
    final radius = (size.width - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    const segments = [
      (Color(0xFFFFA62B), 0.46),
      (Color(0xFF2B83EA), 0.34),
      (Color(0xFFFF5569), 0.20),
    ];

    var start = -math.pi / 2;
    for (final segment in segments) {
      paint.color = segment.$1;
      final sweep = math.pi * 2 * segment.$2;
      canvas.drawArc(rect, start, sweep, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
