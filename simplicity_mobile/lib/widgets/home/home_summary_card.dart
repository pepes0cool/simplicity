import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/widgets/home/home_design.dart';

class HomeSummaryCard extends StatelessWidget {
  final Color cardColor;

  const HomeSummaryCard({super.key, required this.cardColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Today’s sumary', style: homeTextStyle(size: 16)),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SvgPicture.asset(
                    Assets.images.meal.caloriesRed.path,
                    width: 16,
                    height: 16,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Calories',
                    style: homeTextStyle(
                      size: 13,
                      weight: FontWeight.w600,
                      color: const Color(0xFFF8133C),
                      height: 1.22,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '93 eaten',
                    style: TextStyle(fontSize: 12, color: homeSoftTextColor),
                  ),
                  SizedBox(height: 2),
                  Text(
                    '0 burned',
                    style: TextStyle(fontSize: 12, color: homeSoftTextColor),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '1,708',
                style: homeTextStyle(
                  size: 24,
                  weight: FontWeight.w700,
                  height: 1.4,
                ),
              ),
              const SizedBox(width: 6),
              Text('left', style: homeTextStyle(size: 15)),
            ],
          ),
          const SizedBox(height: 8),
          LinearPercentIndicator(
            padding: EdgeInsets.zero,
            lineHeight: 8,
            percent: 0.05,
            backgroundColor: const Color(0x33F8133C),
            progressColor: const Color(0xFFF8133C),
            barRadius: const Radius.circular(410),
          ),
          const SizedBox(height: 16),
          Text('Macronutrients', style: homeTextStyle(size: 15)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MacroStat(
                  color: const Color(0xFF8AC926),
                  label: 'Carbs',
                  valueText: '60/200g',
                  percent: 0.30,
                  assetPath: Assets.images.meal.caloriesGreen.path,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _MacroStat(
                  color: const Color(0xFFFFCA3A),
                  label: 'Protein',
                  valueText: '13/150g',
                  percent: 0.09,
                  assetPath: Assets.images.meal.protein.path,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _MacroStat(
                  color: const Color(0xFF1D88FE),
                  label: 'Fat',
                  valueText: '20/60g',
                  percent: 0.34,
                  assetPath: Assets.images.meal.fat.path,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFF8133C),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  "Log today's food",
                  style: homeTextStyle(size: 16, weight: FontWeight.w600),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.edit_outlined, color: Colors.white, size: 18),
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
  final String assetPath;

  const _MacroStat({
    required this.color,
    required this.label,
    required this.valueText,
    required this.percent,
    required this.assetPath,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SvgPicture.asset(assetPath, width: 16, height: 16),
            const SizedBox(width: 6),
            Text(
              label,
              style: homeTextStyle(
                size: 13,
                weight: FontWeight.w600,
                color: color,
                height: 1.22,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          valueText,
          style: homeTextStyle(size: 15, weight: FontWeight.w700, height: 1.22),
        ),
        const SizedBox(height: 6),
        LinearPercentIndicator(
          padding: EdgeInsets.zero,
          lineHeight: 3,
          percent: percent.clamp(0.0, 1.0),
          backgroundColor: Colors.black,
          progressColor: color,
          barRadius: const Radius.circular(6),
        ),
      ],
    );
  }
}
