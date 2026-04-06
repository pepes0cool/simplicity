import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/widgets/home/home_design.dart';

class HomeProgramCard extends StatelessWidget {
  final Color cardColor;

  const HomeProgramCard({super.key, required this.cardColor});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isCompact = width < 360;
        final metricSpacing = isCompact ? AppSpacing.xs : AppSpacing.sm;
        final ringSize = ((width - (metricSpacing * 2)) / 3).clamp(72.0, 93.0);
        final metrics = [
          const _ProgramMetric(
            color: Color(0xFF1D88FE),
            progress: 0.75,
            valueText: '12',
            label: 'Programs',
          ),
          _ProgramMetric(
            color: const Color(0xFFFF5A65),
            progress: 0.80,
            valueText: '20.000+',
            label: isCompact ? 'Kcal' : 'Kcal burned',
          ),
          _ProgramMetric(
            color: const Color(0xFF05C168),
            progress: 0.62,
            valueText: '1.125 min',
            label: isCompact ? 'Minutes' : 'Workout',
          ),
        ];

        return Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(AppRadii.r15),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Current',
                style: homeTextStyle(size: 12, color: homeMutedTextColor),
              ),
              const SizedBox(height: AppSpacing.s5),
              Text(
                '3 active programs',
                style: homeTextStyle(size: 14, weight: FontWeight.w600),
              ),
              const SizedBox(height: AppSpacing.sm),
              const Divider(color: homeDividerColor, thickness: 1, height: 1),
              const SizedBox(height: AppSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const _SquareButton(icon: Icons.keyboard_arrow_left_rounded),
                  SizedBox(width: isCompact ? 8 : 16),
                  _MonthPill(compact: isCompact),
                  SizedBox(width: isCompact ? 8 : 16),
                  const _SquareButton(icon: Icons.keyboard_arrow_right_rounded),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < metrics.length; i++) ...[
                    Expanded(
                      child: _RingStat(
                        metric: metrics[i],
                        ringSize: ringSize,
                        compact: isCompact,
                      ),
                    ),
                    if (i != metrics.length - 1) SizedBox(width: metricSpacing),
                  ],
                ],
              ),
              const SizedBox(height: AppSpacing.s14),
              const Divider(color: homeDividerColor, thickness: 1, height: 1),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  Expanded(
                    child: _ActionLink(label: 'Pause plan', compact: isCompact),
                  ),
                  SizedBox(
                    height: 40,
                    child: VerticalDivider(
                      color: homeDividerColor,
                      thickness: 1,
                      width: isCompact ? 10 : 16,
                    ),
                  ),
                  Expanded(
                    child: _ActionLink(
                      label: isCompact ? 'Switch plan' : 'Change plan',
                      compact: isCompact,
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

class _ProgramMetric {
  final Color color;
  final double progress;
  final String valueText;
  final String label;

  const _ProgramMetric({
    required this.color,
    required this.progress,
    required this.valueText,
    required this.label,
  });
}

class _RingStat extends StatelessWidget {
  final _ProgramMetric metric;
  final double ringSize;
  final bool compact;

  const _RingStat({
    required this.metric,
    required this.ringSize,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: ringSize,
          height: ringSize,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: Size.square(ringSize),
                painter: _RingPainter(
                  color: metric.color,
                  progress: metric.progress,
                ),
              ),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: Colors.white,
                size: 24,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          metric.valueText,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: homeTextStyle(size: 14, weight: FontWeight.w700, height: 1.4),
        ),
        const SizedBox(height: AppSpacing.s2),
        Text(
          metric.label,
          textAlign: TextAlign.center,
          maxLines: compact ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: homeTextStyle(size: compact ? 13 : 14),
        ),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  final Color color;
  final double progress;

  const _RingPainter({required this.color, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 12.0;
    final center = size.center(Offset.zero);
    final radius = (size.width - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final basePaint = Paint()
      ..color = Color.alphaBlend(
        color.withValues(alpha: 0.16),
        const Color(0xFF393939),
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    final activePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, basePaint);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      (math.pi * 2) * progress.clamp(0.0, 1.0),
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.progress != progress;
  }
}

class _ActionLink extends StatelessWidget {
  final String label;
  final bool compact;

  const _ActionLink({required this.label, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: compact ? 16 : 18,
              color: Colors.white,
            ),
            SizedBox(width: compact ? 4 : 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: homeTextStyle(size: compact ? 13 : 14),
            ),
          ],
        ),
      ),
    );
  }
}

class _SquareButton extends StatelessWidget {
  final IconData icon;

  const _SquareButton({required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: const Color(0xFF393939),
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Icon(icon, color: Colors.white, size: 20),
    );
  }
}

class _MonthPill extends StatelessWidget {
  final bool compact;

  const _MonthPill({required this.compact});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.s10 : AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF393939),
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            compact ? 'This month' : 'For the month',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: homeTextStyle(size: compact ? 13 : 14),
          ),
          const SizedBox(width: AppSpacing.xs),
          const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: Colors.white,
            size: 18,
          ),
        ],
      ),
    );
  }
}
