import 'package:flutter/material.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';

class HomeSummaryCard extends StatelessWidget {
  final Color cardColor;

  const HomeSummaryCard({super.key, required this.cardColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.32),
            blurRadius: 14,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Today’s sumary',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.local_fire_department,
                      color: Color(0xFFFF4D67), size: 18),
                  const SizedBox(width: 6),
                  Text(
                    'Calories',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.red.shade300,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: const [
                  Text(
                    '93 eaten',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 12,
                      color: Colors.white70,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    '0 burned',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 12,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: const [
              Text(
                '1,708',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              SizedBox(width: 6),
              Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Text(
                  'left',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 14,
                    color: Colors.white70,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          LinearPercentIndicator(
            padding: EdgeInsets.zero,
            lineHeight: 6,
            percent: 0.35,
            backgroundColor: Colors.white.withOpacity(0.12),
            progressColor: Colors.redAccent,
            barRadius: const Radius.circular(12),
          ),
          const SizedBox(height: 10),
          const Text(
            'Macronutrients',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: const [
              Expanded(
                child: _MacroStat(
                  color: Color(0xFF39C060),
                  label: 'Carbs',
                  valueText: '60/200g',
                  percent: 0.3,
                  icon: Icons.eco_outlined,
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: _MacroStat(
                  color: Color(0xFFE8A742),
                  label: 'Protein',
                  valueText: '13/150g',
                  percent: 0.08,
                  icon: Icons.egg_outlined,
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: _MacroStat(
                  color: Color(0xFF4DA1FF),
                  label: 'Fat',
                  valueText: '20/60g',
                  percent: 0.33,
                  icon: Icons.bubble_chart_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFFD1D4E),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFD1D4E).withOpacity(0.35),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                Text(
                  "Log today's food",
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                SizedBox(width: 10),
                Icon(Icons.edit, color: Colors.white, size: 18),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MacroStat extends StatelessWidget {
  final Color color;
  final String label;
  final String valueText;
  final double percent;
  final IconData icon;

  const _MacroStat({
    required this.color,
    required this.label,
    required this.valueText,
    required this.percent,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          valueText,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 14,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 6),
        LinearPercentIndicator(
          padding: EdgeInsets.zero,
          lineHeight: 6,
          percent: percent.clamp(0.0, 1.0),
          backgroundColor: Colors.white.withOpacity(0.12),
          progressColor: color,
          barRadius: const Radius.circular(6),
        ),
      ],
    );
  }
}
