import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

class HomeProgramCard extends StatelessWidget {
  final Color cardColor;

  const HomeProgramCard({super.key, required this.cardColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.35),
            blurRadius: 16,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Current',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 13,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            '3 active programs',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          Divider(color: Colors.white.withOpacity(0.14), thickness: 1),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              _SquareButton(icon: Icons.chevron_left),
              _MonthPill(),
              _SquareButton(icon: Icons.chevron_right),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: const [
              Expanded(
                child: _RingStat(
                  color: Color(0xFF2F8DFF),
                  progress: 0.75,
                  icon: Icons.fitness_center,
                  valueText: '12',
                  label: 'Programs',
                ),
              ),
              SizedBox(width: 16),
              Expanded(
                child: _RingStat(
                  color: Color(0xFFFF6D7A),
                  progress: 0.8,
                  icon: Icons.local_fire_department,
                  valueText: '20.000+',
                  label: 'Kcal burned',
                ),
              ),
              SizedBox(width: 16),
              Expanded(
                child: _RingStat(
                  color: Color(0xFF1FCC6C),
                  progress: 0.62,
                  icon: Icons.timer,
                  valueText: '1.125 min',
                  label: 'Workout',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Divider(color: Colors.white.withOpacity(0.14), thickness: 1),
          const SizedBox(height: 18),
          Row(
            children: [
              const Expanded(
                child: _ActionLink(
                  label: 'Pause program',
                  icon: Icons.pause_circle_filled,
                ),
              ),
              Container(
                width: 1,
                height: 18,
                color: Colors.white.withOpacity(0.2),
              ),
              const Expanded(
                child: _ActionLink(
                  label: 'Change program',
                  icon: Icons.loop,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RingStat extends StatelessWidget {
  final Color color;
  final double progress;
  final IconData icon;
  final String valueText;
  final String label;

  const _RingStat({
    required this.color,
    required this.progress,
    required this.icon,
    required this.valueText,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: 68,
          height: 68,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                PieChartData(
                  startDegreeOffset: -90,
                  sectionsSpace: 0,
                  centerSpaceRadius: 17,
                  sections: [
                    PieChartSectionData(
                      value: progress,
                      color: color,
                      radius: 26,
                      showTitle: false,
                    ),
                    PieChartSectionData(
                      value: (1 - progress).clamp(0.0, 1.0),
                      color: color.withOpacity(0.16),
                      radius: 26,
                      showTitle: false,
                    ),
                  ],
                ),
              ),
              Icon(icon, color: Colors.white, size: 22),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          valueText,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 11,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }
}

class _ActionLink extends StatelessWidget {
  final String label;
  final IconData icon;

  const _ActionLink({required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: Colors.white70),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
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
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: const Color(0xFF2C2C2C),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: Colors.white70, size: 22),
    );
  }
}

class _MonthPill extends StatelessWidget {
  const _MonthPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF3B3B3B),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Text(
            'For the month',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          SizedBox(width: 6),
          Icon(Icons.keyboard_arrow_down, color: Colors.white70),
        ],
      ),
    );
  }
}
