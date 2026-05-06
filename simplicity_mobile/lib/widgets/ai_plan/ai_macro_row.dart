import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/ai_backend_plan.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';

class AiMacroRow extends StatelessWidget {
  final AiPlanDailyTargets targets;

  const AiMacroRow({super.key, required this.targets});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _Pill(
          icon: Icons.local_fire_department_rounded,
          value: '${targets.calories}',
          unit: 'kcal',
          color: AppColors.primary,
        ),
        const SizedBox(width: AppSpacing.xs),
        _Pill(
          icon: Icons.fitness_center_rounded,
          value: '${targets.proteinG.round()}g',
          unit: 'protein',
          color: const Color(0xFF05C168),
        ),
        const SizedBox(width: AppSpacing.xs),
        _Pill(
          icon: Icons.grain_rounded,
          value: '${targets.carbsG.round()}g',
          unit: 'carbs',
          color: const Color(0xFF1D88FE),
        ),
        const SizedBox(width: AppSpacing.xs),
        _Pill(
          icon: Icons.water_drop_rounded,
          value: '${targets.fatG.round()}g',
          unit: 'fat',
          color: const Color(0xFFFFC857),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String value;
  final String unit;
  final Color color;

  const _Pill({
    required this.icon,
    required this.value,
    required this.unit,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.xs,
          horizontal: AppSpacing.xxs,
        ),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(color: color.withValues(alpha: 0.20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 13),
            const SizedBox(height: AppSpacing.xxs),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  height: 1,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              unit,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white54,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
