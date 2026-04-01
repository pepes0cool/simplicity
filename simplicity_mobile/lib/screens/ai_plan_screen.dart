import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/models/ai_plan.dart';
import 'package:simplicity_mobile/services/ai_personalization_service.dart';

class AiPlanScreen extends StatefulWidget {
  final AiPlan plan;

  const AiPlanScreen({super.key, required this.plan});

  @override
  State<AiPlanScreen> createState() => _AiPlanScreenState();
}

class _AiPlanScreenState extends State<AiPlanScreen> {
  bool _regenerating = false;

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    return Scaffold(
      backgroundColor: const Color(0xFF0C0C0C),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Your AI plan',
          style: TextStyle(
            fontFamily: 'Barlow',
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTargets(plan.targets),
            const SizedBox(height: AppSpacing.s14),
            _buildInsights(plan.insights, plan.bmi),
            const SizedBox(height: AppSpacing.s14),
            _buildChart(plan.chart),
            const SizedBox(height: AppSpacing.s14),
            _buildWeeklyPlan(plan.weeklyPlan),
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.lg),
                  ),
                ),
                onPressed: _regenerating ? null : _regenerate,
                icon: _regenerating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.refresh, color: Colors.white),
                label: const Text(
                  'Regenerate plan',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTargets(AiTargets targets) {
    Widget chip(String label, String value) {
      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.s10,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFF171314),
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white70,
              ),
            ),
            const SizedBox(height: AppSpacing.s6),
            Text(
              value,
              style: const TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      children: [
        Expanded(child: chip('Calories', '${targets.calories} kcal')),
        const SizedBox(width: AppSpacing.s10),
        Expanded(child: chip('Protein', '${targets.protein} g')),
        const SizedBox(width: AppSpacing.s10),
        Expanded(child: chip('Carbs', '${targets.carbs} g')),
        const SizedBox(width: AppSpacing.s10),
        Expanded(child: chip('Fat', '${targets.fat} g')),
      ],
    );
  }

  Widget _buildInsights(List<String> insights, double bmi) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s14),
      decoration: BoxDecoration(
        color: const Color(0xFF171314),
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'AI Insights',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          ...insights.map(
            (text) => Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.s6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('• ', style: TextStyle(color: Colors.white70)),
                  Expanded(
                    child: Text(
                      text,
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        color: Colors.white70,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'BMI adjusted: ${bmi.toStringAsFixed(1)}',
            style: const TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white54,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChart(List<AiChartPoint> chart) {
    final spots = chart
        .asMap()
        .entries
        .map((e) => FlSpot(e.key.toDouble(), e.value.value))
        .toList();
    final minY = spots.map((s) => s.y).reduce((a, b) => a < b ? a : b) - 80;
    final maxY = spots.map((s) => s.y).reduce((a, b) => a > b ? a : b) + 80;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s14),
      decoration: BoxDecoration(
        color: const Color(0xFF171314),
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Energy trend',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          SizedBox(
            height: 160,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: (spots.length - 1).toDouble(),
                minY: minY,
                maxY: maxY,
                gridData: FlGridData(show: false),
                titlesData: FlTitlesData(show: false),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    color: AppColors.primary,
                    isCurved: true,
                    barWidth: 3,
                    dotData: FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: AppColors.primary.withValues(alpha: 0.15),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyPlan(List<AiWeeklySession> sessions) {
    final days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final tiles = sessions.asMap().entries.map((entry) {
      final i = entry.key;
      final session = entry.value;
      final day = days[i % days.length];
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(AppSpacing.s14),
        decoration: BoxDecoration(
          color: const Color(0xFF1F1B1C),
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: Colors.white12),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s10,
                vertical: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF2B171B),
                borderRadius: BorderRadius.circular(AppRadii.md),
              ),
              child: Column(
                children: [
                  Text(
                    day,
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 12,
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    session.duration.replaceAll(' mins', 'm'),
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    session.title,
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  Text(
                    session.focus,
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  session.intensity,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                const Icon(Icons.chevron_right, color: Colors.white54),
              ],
            ),
          ],
        ),
      );
    }).toList();

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s14),
      decoration: BoxDecoration(
        color: const Color(0xFF171314),
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'This week',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.s10),
          ...tiles,
        ],
      ),
    );
  }

  Future<void> _regenerate() async {
    setState(() => _regenerating = true);
    final newPlan = await AiPersonalizationService.regeneratePlan();
    if (!mounted) return;
    setState(() {
      _regenerating = false;
    });
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => AiPlanScreen(plan: newPlan)),
    );
  }
}
