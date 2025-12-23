import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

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
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.32),
            blurRadius: 14,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: days
                  .map(
                    (day) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _MiniActivityRing(
                            isActive: day.active,
                            isSelected: day.selected,
                          ),
                          const SizedBox(height: 6),
                          _DayLabel(
                            label: day.label,
                            isSelected: day.selected,
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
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
  final bool isSelected;

  const _MiniActivityRing({required this.isActive, required this.isSelected});

  @override
  Widget build(BuildContext context) {
    final ring = _MiniRing(
      sections: !isActive
          ? const [
              _MiniSection(color: Color(0xFF2C2C2C), value: 1),
            ]
          : const [
              _MiniSection(color: Color(0xFF2F8DFF), value: 0.34),
              _MiniSection(color: Color(0xFFFF6D7A), value: 0.33),
              _MiniSection(color: Color(0xFF1FCC6C), value: 0.33),
            ],
    );

    if (!isSelected) return ring;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF232323),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFDD0426).withOpacity(0.45),
            blurRadius: 8,
            spreadRadius: 1,
          ),
        ],
      ),
      child: ring,
    );
  }
}

class _MiniRing extends StatelessWidget {
  final List<_MiniSection> sections;

  const _MiniRing({required this.sections});

  @override
  Widget build(BuildContext context) {
    const size = 22.0;
    const centerSpace = 7.0;
    const radius = 11.0;

    return SizedBox(
      width: size,
      height: size,
      child: PieChart(
        PieChartData(
          startDegreeOffset: -90,
          sectionsSpace: 0,
          centerSpaceRadius: centerSpace,
          sections: sections
              .map(
                (s) => PieChartSectionData(
                  value: s.value,
                  color: s.color,
                  radius: radius,
                  showTitle: false,
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}

class _MiniSection {
  final double value;
  final Color color;

  const _MiniSection({required this.color, required this.value});
}

class _DayLabel extends StatelessWidget {
  final String label;
  final bool isSelected;

  const _DayLabel({
    required this.label,
    required this.isSelected,
  });

  @override
  Widget build(BuildContext context) {
    if (!isSelected) {
      return Text(
        label,
        style: const TextStyle(
          fontFamily: 'Barlow',
          fontSize: 12,
          color: Colors.white60,
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF2C2C2C),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'Barlow',
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}
