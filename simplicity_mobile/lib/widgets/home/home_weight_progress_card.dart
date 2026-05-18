import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/body_metrics.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/widgets/home/home_design.dart';

class HomeWeightProgressCard extends StatefulWidget {
  final Color cardColor;

  const HomeWeightProgressCard({super.key, required this.cardColor});

  @override
  State<HomeWeightProgressCard> createState() => _HomeWeightProgressCardState();
}

class _HomeWeightProgressCardState extends State<HomeWeightProgressCard> {
  static const _ranges = <int>[1, 3, 6, 12];
  int _selectedMonths = 3;
  BodyMetricsResponse? _metrics;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadMetrics();
  }

  Future<void> _loadMetrics() async {
    setState(() => _loading = true);
    try {
      final now = DateTime.now();
      final start = DateTime(now.year, now.month - _selectedMonths, now.day);
      final metrics = await ApiService.fetchBodyMetrics(
        startDate: start,
        endDate: now,
      );
      if (!mounted) return;
      setState(() {
        _metrics = metrics;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _metrics = null;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final metrics = _metrics;
    final points = metrics?.points ?? const <BodyMetricPoint>[];
    final summary = metrics?.summary;
    final delta = summary?.deltaKg ?? 0;
    final deltaText = delta == 0
        ? '0.0 kg'
        : '${delta > 0 ? '+' : ''}${delta.toStringAsFixed(1)} kg';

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
                  'Weight progress',
                  style: homeTextStyle(size: 16, weight: FontWeight.w700),
                ),
              ),
              _DeltaBadge(text: deltaText, trend: summary?.trend ?? 'stable'),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            children: [
              for (final range in _ranges)
                ChoiceChip(
                  label: Text('${range}M'),
                  selected: _selectedMonths == range,
                  onSelected: (_) {
                    setState(() => _selectedMonths = range);
                    _loadMetrics();
                  },
                  selectedColor: AppColors.primaryAccent,
                  backgroundColor: Colors.white10,
                  labelStyle: TextStyle(
                    color: _selectedMonths == range
                        ? Colors.white
                        : Colors.white70,
                    fontFamily: 'Barlow',
                    fontWeight: FontWeight.w700,
                  ),
                  side: BorderSide.none,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 142,
            width: double.infinity,
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : CustomPaint(
                    painter: _WeightChartPainter(points),
                    child: points.isEmpty
                        ? _WeightEmptyState(currentWeight: summary?.endWeightKg)
                        : null,
                  ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            summary?.suggestion ??
                'Update your weight regularly to see your progress trend.',
            style: const TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white70,
              fontSize: 13,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _DeltaBadge extends StatelessWidget {
  final String text;
  final String trend;

  const _DeltaBadge({required this.text, required this.trend});

  @override
  Widget build(BuildContext context) {
    final color = switch (trend) {
      'up' => const Color(0xFFFFC857),
      'down' => const Color(0xFF05C168),
      _ => Colors.white54,
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadii.r410),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'Barlow',
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _WeightEmptyState extends StatelessWidget {
  final double? currentWeight;

  const _WeightEmptyState({this.currentWeight});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        currentWeight != null && currentWeight! > 0
            ? 'Current weight: ${currentWeight!.toStringAsFixed(1)} kg\nUpdate again later to draw your trend.'
            : 'Update your weight in Profile to start the chart.',
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontFamily: 'Barlow',
          color: Colors.white54,
          fontSize: 13,
          height: 1.35,
        ),
      ),
    );
  }
}

class _WeightChartPainter extends CustomPainter {
  final List<BodyMetricPoint> points;

  const _WeightChartPainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 4.0;
    const rightPad = 4.0;
    const topPad = 12.0;
    const bottomPad = 24.0;
    final chartWidth = size.width - leftPad - rightPad;
    final chartHeight = size.height - topPad - bottomPad;

    final weights = points.map((point) => point.weightKg).toList();
    final hasPoints = weights.isNotEmpty;
    final minWeight = hasPoints ? weights.reduce(math.min) : 0.0;
    final maxWeight = hasPoints ? weights.reduce(math.max) : 0.0;
    final range = math.max(maxWeight - minWeight, 1.0);
    final startDate = hasPoints ? points.first.recordedAt : DateTime.now();
    final endDate = hasPoints ? points.last.recordedAt : startDate;
    final totalMs = math.max(endDate.difference(startDate).inMilliseconds, 1);

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = topPad + chartHeight * (i / 3);
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(size.width - rightPad, y),
        gridPaint,
      );
    }

    final axisPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(leftPad, topPad),
      Offset(leftPad, topPad + chartHeight),
      axisPaint,
    );
    canvas.drawLine(
      Offset(leftPad, topPad + chartHeight),
      Offset(size.width - rightPad, topPad + chartHeight),
      axisPaint,
    );

    if (!hasPoints) {
      _drawLabel(canvas, 'kg', Offset(0, 0));
      _drawLabel(canvas, 'Time', Offset(size.width - 28, size.height - 18));
      return;
    }

    Offset pointOffset(BodyMetricPoint point) {
      final xRatio = points.length == 1
          ? 0.5
          : point.recordedAt.difference(startDate).inMilliseconds / totalMs;
      final yRatio = (point.weightKg - minWeight) / range;
      return Offset(
        leftPad + chartWidth * xRatio,
        topPad + chartHeight * (1 - yRatio),
      );
    }

    if (points.length > 1) {
      final path = Path()
        ..moveTo(pointOffset(points.first).dx, pointOffset(points.first).dy);
      for (final point in points.skip(1)) {
        final offset = pointOffset(point);
        path.lineTo(offset.dx, offset.dy);
      }

      final linePaint = Paint()
        ..color = AppColors.primaryAccent
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path, linePaint);

      final fillPath = Path.from(path)
        ..lineTo(pointOffset(points.last).dx, topPad + chartHeight)
        ..lineTo(pointOffset(points.first).dx, topPad + chartHeight)
        ..close();
      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.primaryAccent.withValues(alpha: 0.22),
            AppColors.primaryAccent.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(0, topPad, size.width, chartHeight));
      canvas.drawPath(fillPath, fillPaint);
    }

    final dotPaint = Paint()..color = Colors.white;
    final dotPoints = points.length == 1
        ? [points.first]
        : [points.first, points.last];
    for (final point in dotPoints) {
      canvas.drawCircle(pointOffset(point), 4, dotPaint);
    }

    _drawLabel(canvas, '${maxWeight.toStringAsFixed(1)} kg', Offset(0, 0));
    _drawLabel(
      canvas,
      '${minWeight.toStringAsFixed(1)} kg',
      Offset(0, size.height - 18),
    );
  }

  void _drawLabel(Canvas canvas, String text, Offset offset) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: Colors.white54,
          fontSize: 10,
          fontFamily: 'Barlow',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _WeightChartPainter oldDelegate) {
    return oldDelegate.points != points;
  }
}
