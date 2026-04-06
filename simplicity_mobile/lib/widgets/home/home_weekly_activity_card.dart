import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/widgets/home/home_design.dart';

class HomeWeeklyActivityCard extends StatelessWidget {
  final Color cardColor;

  const HomeWeeklyActivityCard({super.key, required this.cardColor});

  @override
  Widget build(BuildContext context) {
    const days = [
      _WeekDayData(label: 'MO', active: true),
      _WeekDayData(label: 'TU', active: true),
      _WeekDayData(label: 'WE', active: true),
      _WeekDayData(label: 'TH', active: true),
      _WeekDayData(label: 'FR', active: true, selected: true),
      _WeekDayData(label: 'SA'),
      _WeekDayData(label: 'SU'),
    ];

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(AppRadii.r15),
      ),
      child: Column(
        children: [
          Row(
            children: days
                .map(
                  (day) => Expanded(
                    child: Center(
                      child: _MiniActivityRing(isActive: day.active),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: AppSpacing.sm),
          const Divider(color: homeDividerColor, thickness: 1, height: 1),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: days
                .map(
                  (day) => Expanded(
                    child: Center(
                      child: _DayLabel(
                        label: day.label,
                        isSelected: day.selected,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}

class _WeekDayData {
  final String label;
  final bool active;
  final bool selected;

  const _WeekDayData({
    required this.label,
    this.active = false,
    this.selected = false,
  });
}

class _MiniActivityRing extends StatelessWidget {
  final bool isActive;

  const _MiniActivityRing({required this.isActive});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 36,
      height: 36,
      child: CustomPaint(painter: _MiniRingPainter(isActive: isActive)),
    );
  }
}

class _MiniRingPainter extends CustomPainter {
  final bool isActive;

  const _MiniRingPainter({required this.isActive});

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 3.5;
    final center = size.center(Offset.zero);
    final radius = (size.width - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final basePaint = Paint()
      ..color = const Color(0xFF393939)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, basePaint);

    if (!isActive) return;

    const colors = [Color(0xFF1D88FE), Color(0xFFFF5A65), Color(0xFF05C168)];
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    double start = -math.pi / 2;
    const totalSweep = math.pi * 1.65;
    const gap = math.pi * 0.08;
    const ratios = [0.34, 0.33, 0.33];

    for (var i = 0; i < colors.length; i++) {
      paint.color = colors[i];
      final sweep = totalSweep * ratios[i];
      canvas.drawArc(rect, start, sweep, false, paint);
      start += sweep + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _MiniRingPainter oldDelegate) {
    return oldDelegate.isActive != isActive;
  }
}

class _DayLabel extends StatelessWidget {
  final String label;
  final bool isSelected;

  const _DayLabel({required this.label, required this.isSelected});

  @override
  Widget build(BuildContext context) {
    if (!isSelected) {
      return Text(
        label,
        style: homeTextStyle(size: 14, color: const Color(0xFFA5A5A5)),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.s3,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF393939),
        borderRadius: BorderRadius.circular(AppRadii.r3),
      ),
      child: Text(label, style: homeTextStyle(size: 14)),
    );
  }
}
