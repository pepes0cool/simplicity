import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/models/workout_session.dart';
import 'package:simplicity_mobile/screens/dashboard_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/widgets/app_bottom_nav.dart';

class WorkoutSummaryScreen extends StatefulWidget {
  final int sessionId;

  const WorkoutSummaryScreen({super.key, required this.sessionId});

  @override
  State<WorkoutSummaryScreen> createState() => _WorkoutSummaryScreenState();
}

class _WorkoutSummaryScreenState extends State<WorkoutSummaryScreen> {
  late Future<_WorkoutSummaryPayload> _payloadFuture;

  @override
  void initState() {
    super.initState();
    _payloadFuture = _loadSummary();
  }

  Future<_WorkoutSummaryPayload> _loadSummary() async {
    final results = await Future.wait([
      ApiService.getWorkoutSessionSummary(widget.sessionId),
      ApiService.getWorkoutHistoryDetail(widget.sessionId),
    ]);
    return _WorkoutSummaryPayload(
      summary: results[0] as WorkoutSessionSummary,
      history: results[1] as WorkoutHistoryDetail,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      body: SafeArea(
        child: FutureBuilder<_WorkoutSummaryPayload>(
          future: _payloadFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              );
            }
            if (snapshot.hasError) {
              return _buildError(snapshot.error.toString());
            }
            return _buildContent(snapshot.data!);
          },
        ),
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: 1,
        onChanged: (index) {
          DashboardScreen.switchToExistingTab(context, index);
        },
      ),
    );
  }

  Widget _buildError(String message) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 14,
            color: Colors.white70,
          ),
        ),
      ),
    );
  }

  Widget _buildContent(_WorkoutSummaryPayload payload) {
    final summary = payload.summary;
    final history = payload.history;
    final workoutTime = Duration(
      minutes: summary.durationMinutes,
      seconds: summary.durationSeconds,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1A1C20),
          borderRadius: BorderRadius.circular(AppRadii.xxxl),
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
              const SizedBox(height: AppSpacing.s10),
              Text(
                summary.workoutTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 14,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: AppSpacing.s18),
              _WorkoutDonut(itemCount: history.exercises.length),
              const SizedBox(height: AppSpacing.s18),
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
                      value: _formatDate(summary.endTime ?? summary.startTime),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s14),
              Row(
                children: [
                  Expanded(
                    child: _SummaryStatCard(
                      label: 'Calories',
                      value: '${summary.totalCaloriesBurned.round()} kcal',
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s10),
                  Expanded(
                    child: _SummaryStatCard(
                      label: 'Volume',
                      value: '${summary.totalVolumeKg.toStringAsFixed(1)} kg',
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s10),
                  Expanded(
                    child: _SummaryStatCard(
                      label: 'Sets',
                      value: summary.totalSetsCompleted.toString(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s18),
              Expanded(
                child: ListView.separated(
                  physics: const BouncingScrollPhysics(),
                  itemCount: history.exercises.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    final item = history.exercises[index];
                    return Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF232529),
                        borderRadius: BorderRadius.circular(AppRadii.xl),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.s14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.exerciseName,
                              style: AppTextStyles.buttonLabel,
                            ),
                            const SizedBox(height: AppSpacing.s10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: item.sets
                                  .map(
                                    (set) => _SetChip(
                                      label:
                                          'Set ${set.setNumber}: ${set.repsCompleted} reps'
                                          '${set.weightKg > 0 ? ' • ${set.weightKg.toStringAsFixed(1)} kg' : ''}',
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.s14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    DashboardScreen.switchToExistingTab(context, 1);
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.md,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.xl),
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
    );
  }

  static String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  static String _formatDate(DateTime? value) {
    if (value == null) return '--/--/----';
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    final year = value.year.toString();
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '$month/$day/$year $hour:$minute';
  }
}

class _WorkoutSummaryPayload {
  final WorkoutSessionSummary summary;
  final WorkoutHistoryDetail history;

  const _WorkoutSummaryPayload({required this.summary, required this.history});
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
        const SizedBox(height: AppSpacing.s6),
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

class _SummaryStatCard extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryStatCard({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s10,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(AppRadii.xl),
      ),
      child: Column(
        children: [
          Text(
            value,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 12,
              color: Colors.white70,
            ),
          ),
        ],
      ),
    );
  }
}

class _SetChip extends StatelessWidget {
  final String label;

  const _SetChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s10,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF35363A),
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'Barlow',
          fontSize: 12,
          color: Colors.white,
        ),
      ),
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
              color: AppColors.screenBackground,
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
